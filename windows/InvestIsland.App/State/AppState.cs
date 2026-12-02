using System.Diagnostics;
using System.Windows.Threading;
using InvestIsland.App.Native;
using InvestIsland.Core.Models;
using InvestIsland.Core.Services;

namespace InvestIsland.App.State;

public enum IslandPresentationState
{
    Compact,
    PeekIsland,
    Expanded,
    LiveAlert,
    LiveNews
}

public enum IslandTab
{
    Portfolio,
    Watchlist,
    News,
    Alerts
}

public sealed class AppState
{
    private readonly StorageService _storage = new();
    private readonly MarketDataService _marketService = new();
    private readonly MarketNewsService _newsService = new();

    private readonly DispatcherTimer _refreshTimer = new();
    private readonly DispatcherTimer _tickerTimer = new();
    private readonly DispatcherTimer _newsTimer = new();
    private readonly DispatcherTimer _bannerTimer = new();

    private readonly HashSet<string> _notifiedAutoMoves = new();
    private readonly HashSet<string> _seenNewsIds = new();
    private readonly Queue<TriggeredAlert> _pendingAlerts = new();
    private readonly Queue<MarketNewsItem> _pendingNews = new();
    private bool _hasSeededNews;
    private DateTime? _lastNewsNotificationAt;
    private bool _isRefreshing;
    private bool _isRefreshingNews;

    public List<WatchlistItem> Watchlist { get; private set; }
    public List<PortfolioPosition> Portfolio { get; private set; }
    public List<PriceAlert> Alerts { get; private set; }
    public AppSettings Settings { get; private set; }

    public Dictionary<string, MarketQuote> Quotes { get; } = new(StringComparer.OrdinalIgnoreCase);
    public List<MarketNewsItem> NewsItems { get; private set; } = new();

    public IslandPresentationState Presentation { get; private set; } = IslandPresentationState.Compact;
    public IslandTab SelectedTab { get; set; } = IslandTab.Portfolio;
    public MarketCategory? SelectedCategoryFilter { get; set; }
    public string? DetailSymbol { get; set; }
    public ChartRange DetailRange { get; set; } = ChartRange.Day;
    public List<double> DetailSparkline { get; private set; } = new();

    public TriggeredAlert? ActiveAlert { get; private set; }
    public MarketNewsItem? ActiveNews { get; private set; }

    public int TickerIndex { get; private set; }
    public DateTime? LastUpdated { get; private set; }
    public string? StatusMessage { get; private set; }

    public event Action? StateChanged;
    public event Action? LayoutChanged;
    public event Action<int>? OpenManagementRequested;
    public event Action? OpenOnboardingRequested;

    public AppState()
    {
        var loaded = _storage.LoadAll();
        Watchlist = loaded.Watchlist;
        Portfolio = loaded.Portfolio;
        Alerts = loaded.Alerts;
        Settings = loaded.Settings;

        _refreshTimer.Tick += async (_, _) => await RefreshMarketDataAsync();
        _tickerTimer.Tick += (_, _) => AdvanceTicker();
        _newsTimer.Tick += async (_, _) => await RefreshNewsAsync(notifyNewImportant: true);
        _bannerTimer.Tick += (_, _) => DismissBanner();

        RestartTimers();
        _ = RefreshMarketDataAsync();
        _ = RefreshNewsAsync(notifyNewImportant: false);
    }

    public ResolvedLanguage Lang => Settings.Language.Resolve();
    public string T(string tr, string en) => Lang.T(tr, en);

    public bool IsLightTheme => Settings.Theme switch
    {
        AppTheme.Light => true,
        AppTheme.Dark => false,
        _ => TaskbarInterop.IsWindowsAppsLightTheme()
    };

    public bool IsUsingDelayedData =>
        Settings.DataProvider == MarketDataProvider.YahooFree || string.IsNullOrWhiteSpace(Settings.ApiKey);

    public string DataProviderStatusText =>
        IsUsingDelayedData ? T("~15dk Gecikmeli", "~15m Delayed") : Settings.DataProvider.ShortBadge(Lang);

    public ExchangeRates ExchangeRates => new(
        Quotes.TryGetValue(PopularSymbols.UsdTrySymbol, out var u) ? u.Price : 36.0,
        Quotes.TryGetValue(PopularSymbols.EurTrySymbol, out var e) ? e.Price : 39.0
    );

    public PortfolioSummary PortfolioSummary =>
        PortfolioCalculator.Calculate(Portfolio, Quotes, Settings.BaseCurrency, ExchangeRates);

    public IReadOnlyList<WatchlistItem> ActiveListItems =>
        Settings.CompactMode == CompactDisplayMode.PopularMarkets
            ? PopularSymbols.FeaturedPopular
            : (Watchlist.Count > 0 ? Watchlist : PopularSymbols.CreateStarterWatchlist());

    public WatchlistItem? PinnedItem
    {
        get
        {
            if (!string.IsNullOrWhiteSpace(Settings.PinnedSymbol))
            {
                var found = Watchlist.FirstOrDefault(x => x.Symbol.Equals(Settings.PinnedSymbol, StringComparison.OrdinalIgnoreCase))
                    ?? PopularSymbols.All.FirstOrDefault(x => x.Symbol.Equals(Settings.PinnedSymbol, StringComparison.OrdinalIgnoreCase));
                if (found is not null) return found;
            }
            return Watchlist.FirstOrDefault();
        }
    }

    public WatchlistItem? CurrentRotatingItem
    {
        get
        {
            var list = ActiveListItems;
            return list.Count == 0 ? null : list[TickerIndex % list.Count];
        }
    }

    public (WatchlistItem Item, MarketQuote Quote)? CurrentTopMover =>
        TopMoverSelector.SelectTopMover(ActiveListItems, Quotes, Settings.TopMoverDirection);

    public List<string> AllTrackedSymbols
    {
        get
        {
            var set = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var w in Watchlist) set.Add(w.Symbol);
            foreach (var p in Portfolio) set.Add(p.Symbol);
            foreach (var a in Alerts.Where(x => x.IsEnabled)) set.Add(a.Symbol);
            if (!string.IsNullOrWhiteSpace(Settings.PinnedSymbol)) set.Add(Settings.PinnedSymbol);
            if (Settings.CompactMode == CompactDisplayMode.PopularMarkets)
                foreach (var pop in PopularSymbols.FeaturedPopular) set.Add(pop.Symbol);
            return set.ToList();
        }
    }

    public void RestartTimers()
    {
        _refreshTimer.Stop();
        _refreshTimer.Interval = TimeSpan.FromSeconds(Math.Max(10, Settings.RefreshIntervalSeconds));
        _refreshTimer.Start();

        _tickerTimer.Stop();
        _tickerTimer.Interval = TimeSpan.FromSeconds(Math.Max(2, Settings.TickerRotationSeconds));
        _tickerTimer.Start();

        _newsTimer.Stop();
        if (Settings.NewsNotificationsEnabled)
        {
            _newsTimer.Interval = TimeSpan.FromMinutes(3);
            _newsTimer.Start();
        }
    }

    private void AdvanceTicker()
    {
        var count = ActiveListItems.Count;
        if (count <= 1) return;
        TickerIndex = (TickerIndex + 1) % count;
        NotifyStateChanged();
    }

    public void SaveSettings(bool relayout = false, bool refreshData = false, bool refreshNews = false)
    {
        _storage.SaveSettings(Settings);
        TaskbarInterop.SetLaunchAtStartup(Settings.LaunchAtWindowsStartup);
        TickerIndex = 0;
        RestartTimers();
        if (relayout) LayoutChanged?.Invoke();
        NotifyStateChanged();
        if (refreshData) _ = RefreshMarketDataAsync();
        if (refreshNews) _ = RefreshNewsAsync(notifyNewImportant: false);
    }

    public async Task RefreshMarketDataAsync()
    {
        if (_isRefreshing) return;
        _isRefreshing = true;
        try
        {
            var fetched = await _marketService.FetchQuotesAsync(
                AllTrackedSymbols,
                Settings.DataProvider,
                Settings.ApiKey);

            if (fetched.Count > 0)
            {
                foreach (var (sym, q) in fetched) Quotes[sym] = q;
                LastUpdated = DateTime.Now;
                StatusMessage = null;
                EvaluateAlerts();
            }
            else if (Quotes.Count == 0)
            {
                StatusMessage = T("Çevrimdışı — veri bekleniyor", "Offline — waiting for quotes");
            }
        }
        catch
        {
            StatusMessage = T("Bağlantı yenilenemedi", "Connection failed");
        }
        finally
        {
            _isRefreshing = false;
            NotifyStateChanged();
        }
    }

    public async Task RefreshNewsAsync(bool notifyNewImportant)
    {
        if (_isRefreshingNews) return;
        _isRefreshingNews = true;
        try
        {
            var trackedNames = Watchlist.Select(w => w.Name)
                .Concat(Portfolio.Select(p => p.Name))
                .Where(n => !string.IsNullOrWhiteSpace(n))
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .ToList();

            var fetched = await _newsService.FetchNewsAsync(
                AllTrackedSymbols,
                Settings.NewsScope,
                Settings.EnabledNewsSources,
                assetNames: trackedNames,
                customKeywords: Settings.NewsFilterKeywords);

            if (fetched.Count == 0) return;
            NewsItems = fetched;

            if (!_hasSeededNews)
            {
                foreach (var item in fetched) _seenNewsIds.Add(item.Id);
                _hasSeededNews = true;
                return;
            }

            if (!notifyNewImportant || !Settings.NewsNotificationsEnabled)
            {
                foreach (var item in fetched) _seenNewsIds.Add(item.Id);
                return;
            }

            var nowUtc = DateTime.UtcNow;
            var candidates = new List<MarketNewsItem>();
            foreach (var item in fetched)
            {
                if (_seenNewsIds.Add(item.Id) && MarketNewsService.ShouldNotify(item, Settings.NewsScope, nowUtc))
                    candidates.Add(item);
            }

            // Anti-spam cooldown: at most 1 highest-priority relevant news notification every 10 minutes
            bool cooldownElapsed = !_lastNewsNotificationAt.HasValue || (nowUtc - _lastNewsNotificationAt.Value).TotalMinutes >= 10.0;
            if (cooldownElapsed && candidates.Count > 0)
            {
                var best = candidates
                    .OrderByDescending(c => c.IsPersonalizedMatch)
                    .ThenByDescending(c => c.PublishedAt)
                    .First();
                _lastNewsNotificationAt = nowUtc;
                EnqueueNews(best);
            }
        }
        finally
        {
            _isRefreshingNews = false;
            NotifyStateChanged();
        }
    }

    public async Task OpenDetailAsync(string symbol)
    {
        DetailSymbol = symbol;
        DetailRange = ChartRange.Day;
        DetailSparkline = Quotes.TryGetValue(symbol, out var q) ? new List<double>(q.Sparkline) : new List<double>();
        NotifyStateChanged();
        await LoadDetailChartAsync(symbol, ChartRange.Day);
    }

    public async Task SelectDetailRangeAsync(ChartRange range)
    {
        if (DetailSymbol is null) return;
        DetailRange = range;
        NotifyStateChanged();
        await LoadDetailChartAsync(DetailSymbol, range);
    }

    private async Task LoadDetailChartAsync(string symbol, ChartRange range)
    {
        try
        {
            var series = await _marketService.FetchSparklineAsync(symbol, range);
            if (series.Count > 0 && DetailSymbol == symbol)
            {
                DetailSparkline = series;
                NotifyStateChanged();
            }
        }
        catch { }
    }

    public void CloseDetail()
    {
        DetailSymbol = null;
        NotifyStateChanged();
    }

    public Task<List<SymbolSearchResult>> SearchSymbolsAsync(string query) =>
        _marketService.SearchSymbolsAsync(query);

    public Task<(bool Success, string Message)> TestApiConnectionAsync() =>
        _marketService.TestApiConnectionAsync(Settings.DataProvider, Settings.ApiKey, Lang);

    // MARK: - Presentation & Banners

    public void PeekIsland()
    {
        _bannerTimer.Stop();
        Presentation = IslandPresentationState.PeekIsland;
        LayoutChanged?.Invoke();
        NotifyStateChanged();
    }

    public void ExpandIsland(IslandTab? tab = null)
    {
        if (tab.HasValue) SelectedTab = tab.Value;
        _bannerTimer.Stop();
        Presentation = IslandPresentationState.Expanded;
        LayoutChanged?.Invoke();
        NotifyStateChanged();
    }

    public void CollapseIsland()
    {
        DetailSymbol = null;
        Presentation = IslandPresentationState.Compact;
        LayoutChanged?.Invoke();
        NotifyStateChanged();
    }

    public void ToggleExpand()
    {
        if (Presentation == IslandPresentationState.Expanded) CollapseIsland();
        else ExpandIsland();
    }

    private void EvaluateAlerts()
    {
        var names = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        foreach (var w in Watchlist) names[w.Symbol] = w.DisplaySymbol;
        foreach (var p in Portfolio) names[p.Symbol] = p.DisplaySymbol;

        var (triggered, newKeys) = AlertEngine.Evaluate(
            Alerts, Quotes, Settings.AutoMoveAlertPercent, names, _notifiedAutoMoves, Lang);

        _notifiedAutoMoves.UnionWith(newKeys);
        if (triggered.Count > 0)
        {
            _storage.SaveAlerts(Alerts);
            foreach (var alert in triggered) EnqueueAlert(alert);
        }
    }

    private void EnqueueAlert(TriggeredAlert alert)
    {
        if (Presentation is IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews)
            _pendingAlerts.Enqueue(alert);
        else
            PresentAlert(alert);
    }

    private void EnqueueNews(MarketNewsItem news)
    {
        if (Presentation is IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews)
            _pendingNews.Enqueue(news);
        else
            PresentNews(news);
    }

    private bool IsSuppressedByFullscreen =>
        Settings.DockPosition != TaskbarDockPosition.TopCenter &&
        !TaskbarInterop.IsTaskbarVisibleAndNotFullscreen();

    private void PresentAlert(TriggeredAlert alert)
    {
        ActiveAlert = alert;
        ActiveNews = null;
        Presentation = IslandPresentationState.LiveAlert;
        if (Settings.AlertSoundEnabled && !IsSuppressedByFullscreen) SoundEffects.PlayAlertChime();
        LayoutChanged?.Invoke();
        NotifyStateChanged();
        StartBannerTimer(5.5);
    }

    private void PresentNews(MarketNewsItem news)
    {
        ActiveNews = news;
        ActiveAlert = null;
        Presentation = IslandPresentationState.LiveNews;
        if (Settings.AlertSoundEnabled && !IsSuppressedByFullscreen) SoundEffects.PlayNewsChime();
        LayoutChanged?.Invoke();
        NotifyStateChanged();
        StartBannerTimer(6.5);
    }

    private void StartBannerTimer(double seconds)
    {
        _bannerTimer.Stop();
        _bannerTimer.Interval = TimeSpan.FromSeconds(seconds);
        _bannerTimer.Start();
    }

    public void DismissBanner()
    {
        _bannerTimer.Stop();
        if (_pendingAlerts.Count > 0)
        {
            PresentAlert(_pendingAlerts.Dequeue());
        }
        else if (_pendingNews.Count > 0)
        {
            PresentNews(_pendingNews.Dequeue());
        }
        else if (Presentation is IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews)
        {
            CollapseIsland();
        }
    }

    // MARK: - CRUD

    public bool IsInWatchlist(string symbol) =>
        Watchlist.Any(w => w.Symbol.Equals(symbol, StringComparison.OrdinalIgnoreCase));

    public void AddToWatchlist(WatchlistItem item)
    {
        if (IsInWatchlist(item.Symbol)) return;
        Watchlist.Add(item);
        _storage.SaveWatchlist(Watchlist);
        NotifyStateChanged();
        _ = RefreshMarketDataAsync();
    }

    public void RemoveFromWatchlist(string symbol)
    {
        Watchlist.RemoveAll(w => w.Symbol.Equals(symbol, StringComparison.OrdinalIgnoreCase));
        if (string.Equals(Settings.PinnedSymbol, symbol, StringComparison.OrdinalIgnoreCase))
            Settings.PinnedSymbol = Watchlist.FirstOrDefault()?.Symbol;
        _storage.SaveWatchlist(Watchlist);
        _storage.SaveSettings(Settings);
        NotifyStateChanged();
    }

    public void PinSymbol(string symbol)
    {
        Settings.PinnedSymbol = symbol;
        if (Settings.CompactMode == CompactDisplayMode.Minimal)
            Settings.CompactMode = CompactDisplayMode.PinnedAsset;
        SaveSettings(relayout: true);
    }

    public void AddPosition(PortfolioPosition position)
    {
        Portfolio.Add(position);
        _storage.SavePortfolio(Portfolio);
        NotifyStateChanged();
        _ = RefreshMarketDataAsync();
    }

    public void UpdatePosition(PortfolioPosition position)
    {
        var idx = Portfolio.FindIndex(p => p.Id == position.Id);
        if (idx >= 0)
        {
            Portfolio[idx] = position;
            _storage.SavePortfolio(Portfolio);
            NotifyStateChanged();
            _ = RefreshMarketDataAsync();
        }
    }

    public void DeletePosition(Guid id)
    {
        Portfolio.RemoveAll(p => p.Id == id);
        _storage.SavePortfolio(Portfolio);
        NotifyStateChanged();
    }

    public void ClearPortfolio()
    {
        Portfolio.Clear();
        _storage.SavePortfolio(Portfolio);
        NotifyStateChanged();
    }

    public void AddAlert(PriceAlert alert)
    {
        Alerts.Add(alert);
        _storage.SaveAlerts(Alerts);
        NotifyStateChanged();
        _ = RefreshMarketDataAsync();
    }

    public void ToggleAlert(Guid id)
    {
        var alert = Alerts.FirstOrDefault(a => a.Id == id);
        if (alert is null) return;
        alert.IsEnabled = !alert.IsEnabled;
        if (alert.IsEnabled) alert.LastTriggeredAt = null;
        _storage.SaveAlerts(Alerts);
        NotifyStateChanged();
    }

    public void DeleteAlert(Guid id)
    {
        Alerts.RemoveAll(a => a.Id == id);
        _storage.SaveAlerts(Alerts);
        NotifyStateChanged();
    }

    public void ToggleNewsSource(NewsSource source)
    {
        if (Settings.EnabledNewsSources.Contains(source))
        {
            if (Settings.EnabledNewsSources.Count > 1)
                Settings.EnabledNewsSources.Remove(source);
        }
        else
        {
            Settings.EnabledNewsSources.Add(source);
        }
        SaveSettings(refreshNews: true);
    }

    public (string Display, string Name, MarketCategory Category, AssetCurrency Currency) GetAssetMeta(string symbol)
    {
        var w = Watchlist.FirstOrDefault(x => x.Symbol.Equals(symbol, StringComparison.OrdinalIgnoreCase));
        if (w is not null) return (w.DisplaySymbol, w.Name, w.Category, w.Currency);

        var p = Portfolio.FirstOrDefault(x => x.Symbol.Equals(symbol, StringComparison.OrdinalIgnoreCase));
        if (p is not null) return (p.DisplaySymbol, p.Name, p.Category, p.Currency);

        var pop = PopularSymbols.All.FirstOrDefault(x => x.Symbol.Equals(symbol, StringComparison.OrdinalIgnoreCase));
        if (pop is not null) return (pop.DisplaySymbol, pop.Name, pop.Category, pop.Currency);

        var cat = PopularSymbols.InferCategory(symbol);
        return (PopularSymbols.CleanDisplaySymbol(symbol), symbol, cat, cat == MarketCategory.Bist ? AssetCurrency.TRY : AssetCurrency.USD);
    }

    public void OpenUrl(string url)
    {
        try
        {
            Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
        }
        catch { }
    }

    public void RequestOpenManagement(int tabIndex = 0) => OpenManagementRequested?.Invoke(tabIndex);
    public void RequestOpenOnboarding() => OpenOnboardingRequested?.Invoke();

    public void CompleteOnboarding()
    {
        Settings.HasCompletedOnboarding = true;
        SaveSettings(relayout: true, refreshData: true, refreshNews: true);
    }

    public void NotifyStateChanged() => StateChanged?.Invoke();
}

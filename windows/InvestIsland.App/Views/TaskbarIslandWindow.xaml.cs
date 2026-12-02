using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using System.Windows.Shapes;
using System.Windows.Threading;
using InvestIsland.App.Controls;
using InvestIsland.App.Native;
using InvestIsland.App.State;
using InvestIsland.Core.Models;
using InvestIsland.Core.Services;

namespace InvestIsland.App.Views;

public partial class TaskbarIslandWindow : Window
{
    private readonly AppState _state;
    private readonly DispatcherTimer _hoverOpenTimer = new();
    private readonly DispatcherTimer _hoverCloseTimer = new();
    private readonly DispatcherTimer _topmostTimer = new();
    private readonly DispatcherTimer _marqueeTimer = new();

    private double _marqueeOffset;
    private double _marqueeStripWidth;
    private double _lastTaskbarHeight = 48.0;
    private string _lastMarqueeSignature = "";
    private string _lastFadeSymbol = "";
    private bool _isPointerOver;

    private static readonly SolidColorBrush PositiveBrush = new(Color.FromRgb(46, 214, 122));
    private static readonly SolidColorBrush PositiveLightTaskbarBrush = new(Color.FromRgb(18, 138, 72));
    private static readonly SolidColorBrush NegativeBrush = new(Color.FromRgb(245, 84, 92));
    private static readonly SolidColorBrush NegativeLightTaskbarBrush = new(Color.FromRgb(204, 42, 52));
    private static readonly SolidColorBrush AccentBrush = new(Color.FromRgb(82, 158, 255));
    private static readonly SolidColorBrush GoldBrush = new(Color.FromRgb(245, 194, 61));
    private static readonly SolidColorBrush SubtleBrush = new(Color.FromRgb(152, 152, 164));
    private static readonly SolidColorBrush CardBgBrush = new(Color.FromArgb(16, 255, 255, 255));

    private static readonly SolidColorBrush IslandBlackBrush = new(Color.FromRgb(0, 0, 0));
    private static readonly SolidColorBrush IslandDarkPanelBrush = new(Color.FromRgb(10, 10, 14));
    private static readonly SolidColorBrush IslandBorderBrush = new(Color.FromArgb(36, 255, 255, 255));
    private static readonly SolidColorBrush TransparentHitBrush = new(Color.FromArgb(1, 0, 0, 0));
    private static readonly DropShadowEffect PanelShadow = new()
    {
        Color = Colors.Black,
        BlurRadius = 24,
        ShadowDepth = 4,
        Opacity = 0.45
    };

    public TaskbarIslandWindow(AppState state)
    {
        InitializeComponent();
        _state = state;

        _hoverOpenTimer.Tick += (_, _) =>
        {
            _hoverOpenTimer.Stop();
            if (_isPointerOver && _state.Presentation == IslandPresentationState.Compact)
                _state.ExpandIsland();
        };

        _hoverCloseTimer.Tick += (_, _) =>
        {
            _hoverCloseTimer.Stop();
            if (!_isPointerOver && _state.Presentation == IslandPresentationState.Expanded)
                _state.CollapseIsland();
        };

        // Keep overlay reliably above Windows Taskbar & fullscreen apps
        _topmostTimer.Interval = TimeSpan.FromSeconds(2);
        _topmostTimer.Tick += (_, _) =>
        {
            if (IsVisible) TaskbarInterop.KeepAboveTaskbar(this);
        };

        _marqueeTimer.Interval = TimeSpan.FromMilliseconds(16);
        _marqueeTimer.Tick += (_, _) => TickMarquee();

        Loaded += (_, _) =>
        {
            TaskbarInterop.ConfigureOverlayWindow(this);
            ApplyLayoutAndRender();
            _topmostTimer.Start();
            _marqueeTimer.Start();
        };

        _state.StateChanged += () => Dispatcher.Invoke(RenderCurrentState);
        _state.LayoutChanged += () => Dispatcher.Invoke(ApplyLayoutAndRender);
    }

    private bool IsTopNotchMode => _state.Settings.DockPosition == TaskbarDockPosition.TopCenter;

    private void ApplyLayoutAndRender()
    {
        if (!_state.Settings.IsIslandVisible)
        {
            Hide();
            return;
        }
        if (!IsVisible) Show();

        bool isTop = IsTopNotchMode;
        bool isCompact = _state.Presentation == IslandPresentationState.Compact;

        var (w, h) = TargetContentSize();
        Width = Math.Max(w + 28, 520);
        Height = Math.Max(h + 68, 476);

        var pos = TaskbarInterop.ComputeWindowPosition(this, Width, Height, _state.Settings.DockPosition);
        _lastTaskbarHeight = pos.TaskbarHeight;
        Left = pos.Left;
        Top = pos.Top;

        IslandShell.Width = w;
        IslandShell.Height = isCompact && !isTop ? Math.Max(38, _lastTaskbarHeight - 4) : h;

        IslandShell.VerticalAlignment = isTop ? VerticalAlignment.Top : VerticalAlignment.Bottom;
        IslandShell.HorizontalAlignment = _state.Settings.DockPosition switch
        {
            TaskbarDockPosition.TaskbarLeft => HorizontalAlignment.Left,
            TaskbarDockPosition.TaskbarRight => HorizontalAlignment.Right,
            _ => HorizontalAlignment.Center
        };

        if (isTop)
        {
            // Flush to top bezel (0 top margin!) like macOS Dynamic Island
            IslandShell.Margin = new Thickness(12, 0, 12, 12);
            if (isCompact)
            {
                // Tiny top notch tab — outer container transparent for generous hover area, inner 68x8 visual is pure black
                IslandShell.Background = TransparentHitBrush;
                IslandShell.BorderBrush = Brushes.Transparent;
                IslandShell.BorderThickness = new Thickness(0);
                IslandShell.CornerRadius = new CornerRadius(0);
                IslandShell.Effect = null;
            }
            else
            {
                // Mac-style Dynamic Island dropping cleanly from top screen edge with NO top contour!
                IslandShell.Background = IslandBlackBrush;
                IslandShell.BorderBrush = _state.Presentation == IslandPresentationState.Expanded ? IslandBorderBrush : Brushes.Transparent;
                IslandShell.BorderThickness = _state.Presentation == IslandPresentationState.Expanded ? new Thickness(1, 0, 1, 1) : new Thickness(0);
                IslandShell.CornerRadius = new CornerRadius(0, 0, 22, 22);
                IslandShell.Effect = PanelShadow;
            }
        }
        else
        {
            if (isCompact)
            {
                // Native transparent Windows Taskbar integration: matches Taskbar color directly!
                IslandShell.Margin = new Thickness(4, 0, 4, 2);
                IslandShell.Background = _isPointerOver
                    ? new SolidColorBrush(TaskbarInterop.IsWindowsTaskbarLightTheme() ? Color.FromArgb(18, 0, 0, 0) : Color.FromArgb(20, 255, 255, 255))
                    : TransparentHitBrush;
                IslandShell.BorderBrush = Brushes.Transparent;
                IslandShell.BorderThickness = new Thickness(0);
                IslandShell.CornerRadius = new CornerRadius(6);
                IslandShell.Effect = null;
            }
            else
            {
                // Expanded panel / live banner pops cleanly UPWARD right above the Windows Taskbar
                IslandShell.Margin = new Thickness(10, 10, 10, _lastTaskbarHeight + 8);
                IslandShell.Background = IslandDarkPanelBrush;
                IslandShell.BorderBrush = IslandBorderBrush;
                IslandShell.BorderThickness = new Thickness(1);
                IslandShell.CornerRadius = new CornerRadius(20);
                IslandShell.Effect = PanelShadow;
            }
        }

        TaskbarInterop.KeepAboveTaskbar(this);
        RenderCurrentState();
    }

    private (double Width, double Height) TargetContentSize()
    {
        double userDelta = Math.Clamp(_state.Settings.CompactWidthOffset, -40, 220);

        if (_state.Presentation == IslandPresentationState.Expanded)
            return (488, 412);
        if (_state.Presentation == IslandPresentationState.LiveAlert)
            return (416, 84);
        if (_state.Presentation == IslandPresentationState.LiveNews)
            return (446, 94);

        // Compact state
        if (IsTopNotchMode)
        {
            // Generous invisible hover pad around the tiny 68x8 top notch tab
            return (104, 16);
        }

        // Transparent 2-line Taskbar widget sizing
        return _state.Settings.CompactMode switch
        {
            CompactDisplayMode.Minimal => (98, 42),
            CompactDisplayMode.PortfolioSummary => (Math.Clamp(142 + userDelta, 112, 360), 42),
            CompactDisplayMode.PinnedAsset => (Math.Clamp(156 + userDelta, 118, 360), 42),
            _ => _state.Settings.ListTransitionStyle == ListTransitionStyle.Marquee
                ? (Math.Clamp(260 + userDelta, 170, 520), 42)
                : (Math.Clamp(156 + userDelta, 118, 360), 42)
        };
    }

    private void RenderCurrentState()
    {
        bool isCompact = _state.Presentation == IslandPresentationState.Compact;
        bool showTopTab = isCompact && IsTopNotchMode;
        bool showTaskbarCompact = isCompact && !IsTopNotchMode;

        TopNotchTabView.Visibility = showTopTab ? Visibility.Visible : Visibility.Collapsed;
        CompactView.Visibility = showTaskbarCompact ? Visibility.Visible : Visibility.Collapsed;
        BannerView.Visibility = _state.Presentation is IslandPresentationState.LiveAlert or IslandPresentationState.LiveNews ? Visibility.Visible : Visibility.Collapsed;
        ExpandedView.Visibility = _state.Presentation == IslandPresentationState.Expanded ? Visibility.Visible : Visibility.Collapsed;

        if (showTopTab)
        {
            RenderTopNotchTab();
        }
        else if (showTaskbarCompact)
        {
            RenderTaskbarCompact();
        }
        else if (_state.Presentation == IslandPresentationState.LiveAlert)
        {
            RenderAlertBanner();
        }
        else if (_state.Presentation == IslandPresentationState.LiveNews)
        {
            RenderNewsBanner();
        }
        else if (_state.Presentation == IslandPresentationState.Expanded)
        {
            RenderExpanded();
        }
    }

    // MARK: - 1A. Tiny Top-Center Notch Tab

    private void RenderTopNotchTab()
    {
        var summary = _state.PortfolioSummary;
        TopNotchIndicator.Background = summary.IsDailyPositive ? PositiveBrush : NegativeBrush;
    }

    // MARK: - 1B. Native Transparent 2-Line Windows Taskbar Widget

    private void RenderTaskbarCompact()
    {
        var mode = _state.Settings.CompactMode;
        var lang = _state.Lang;
        bool isLightTaskbar = TaskbarInterop.IsWindowsTaskbarLightTheme();

        var primaryTextBrush = isLightTaskbar
            ? new SolidColorBrush(Color.FromRgb(24, 24, 28))
            : Brushes.White;
        var secondaryTextBrush = isLightTaskbar
            ? new SolidColorBrush(Color.FromRgb(92, 92, 100))
            : new SolidColorBrush(Color.FromRgb(200, 200, 210));
        var posColor = isLightTaskbar ? PositiveLightTaskbarBrush : PositiveBrush;
        var negColor = isLightTaskbar ? NegativeLightTaskbarBrush : NegativeBrush;

        bool useMarquee = mode.UsesListFlow() && _state.Settings.ListTransitionStyle == ListTransitionStyle.Marquee;
        MarqueeCanvas.Visibility = useMarquee ? Visibility.Visible : Visibility.Collapsed;
        CompactStaticStack.Visibility = useMarquee ? Visibility.Collapsed : Visibility.Visible;

        if (useMarquee)
        {
            RebuildMarqueeIfNeeded(isLightTaskbar);
            return;
        }

        CompactBadgeText.Visibility = Visibility.Collapsed;
        CompactTopPriceText.Visibility = Visibility.Visible;
        CompactStatusDot.Visibility = Visibility.Visible;
        CompactBottomChangeText.Visibility = Visibility.Visible;
        CompactTopPrimaryText.Foreground = primaryTextBrush;
        CompactTopPriceText.Foreground = secondaryTextBrush;

        if (mode == CompactDisplayMode.Minimal)
        {
            var summary = _state.PortfolioSummary;
            var color = summary.IsDailyPositive ? posColor : negColor;
            CompactTopPrimaryText.Text = "InvestIsland";
            CompactTopPriceText.Text = "";
            CompactStatusDot.Fill = color;
            CompactBottomChangeText.Text = MarketFormatting.FormatPercent(summary.DailyPnLPercent, true, lang);
            CompactBottomChangeText.Foreground = color;
            return;
        }

        if (mode == CompactDisplayMode.PortfolioSummary)
        {
            var summary = _state.PortfolioSummary;
            var color = summary.IsDailyPositive ? posColor : negColor;
            CompactTopPrimaryText.Text = _state.Settings.PrivacyMode
                ? MarketFormatting.MaskedCurrency(summary.BaseCurrency)
                : MarketFormatting.FormatPrice(summary.TotalValue, summary.BaseCurrency, compact: true, lang: lang);
            CompactTopPriceText.Text = "";
            CompactStatusDot.Fill = color;
            CompactBottomChangeText.Text = (summary.IsDailyPositive ? "▲ " : "▼ ") + MarketFormatting.FormatPercent(summary.DailyPnLPercent, true, lang);
            CompactBottomChangeText.Foreground = color;
            return;
        }

        WatchlistItem? item = mode switch
        {
            CompactDisplayMode.PinnedAsset => _state.PinnedItem,
            _ => _state.Settings.ListTransitionStyle == ListTransitionStyle.TopMover
                ? _state.CurrentTopMover?.Item ?? _state.ActiveListItems.FirstOrDefault()
                : _state.CurrentRotatingItem
        };

        if (mode.UsesListFlow() && _state.Settings.ListTransitionStyle == ListTransitionStyle.TopMover)
        {
            CompactBadgeText.Text = "⚡";
            CompactBadgeText.Visibility = Visibility.Visible;
        }

        var symbolKey = item?.Symbol ?? "";
        if (mode.UsesListFlow() && _state.Settings.ListTransitionStyle == ListTransitionStyle.Fade && symbolKey != _lastFadeSymbol)
        {
            _lastFadeSymbol = symbolKey;
            var fade = new DoubleAnimation(0.2, 1.0, TimeSpan.FromMilliseconds(380));
            CompactStaticStack.BeginAnimation(OpacityProperty, fade);
        }

        // Top line: Symbol + Price | Bottom line: Colored arrow + % Change
        CompactTopPrimaryText.Text = item?.DisplaySymbol ?? "InvestIsland";
        if (item is not null && _state.Quotes.TryGetValue(item.Symbol, out var quote))
        {
            var color = quote.IsPositive ? posColor : negColor;
            CompactTopPriceText.Text = MarketFormatting.FormatPrice(quote.Price, quote.Currency, compact: true, lang: lang);
            CompactStatusDot.Fill = color;
            CompactBottomChangeText.Text = (quote.IsPositive ? "▲ " : "▼ ") + MarketFormatting.FormatPercent(quote.ChangePercent, true, lang);
            CompactBottomChangeText.Foreground = color;
        }
        else
        {
            CompactTopPriceText.Text = "";
            CompactStatusDot.Fill = SubtleBrush;
            CompactBottomChangeText.Text = _state.T("Yükleniyor...", "Loading...");
            CompactBottomChangeText.Foreground = secondaryTextBrush;
        }
    }

    private void RebuildMarqueeIfNeeded(bool isLightTaskbar)
    {
        var items = _state.ActiveListItems;
        var lang = _state.Lang;
        var sig = $"{isLightTaskbar}|" + string.Join("|", items.Select(i =>
        {
            _state.Quotes.TryGetValue(i.Symbol, out var q);
            return $"{i.Symbol}:{q?.Price:0.##}:{q?.ChangePercent:0.##}:{lang}";
        }));
        if (sig == _lastMarqueeSignature && _marqueeStripWidth > 0) return;
        _lastMarqueeSignature = sig;

        PopulateMarqueeStrip(MarqueeStrip1, items, lang, isLightTaskbar);
        PopulateMarqueeStrip(MarqueeStrip2, items, lang, isLightTaskbar);

        MarqueeStrip1.Measure(new Size(double.PositiveInfinity, 40));
        _marqueeStripWidth = Math.Max(120, MarqueeStrip1.DesiredSize.Width + 24);
    }

    private void PopulateMarqueeStrip(StackPanel panel, IReadOnlyList<WatchlistItem> items, ResolvedLanguage lang, bool isLightTaskbar)
    {
        panel.Children.Clear();
        var primaryBrush = isLightTaskbar ? new SolidColorBrush(Color.FromRgb(24, 24, 28)) : Brushes.White;
        var secondaryBrush = isLightTaskbar ? new SolidColorBrush(Color.FromRgb(92, 92, 100)) : new SolidColorBrush(Color.FromRgb(198, 198, 208));
        var posColor = isLightTaskbar ? PositiveLightTaskbarBrush : PositiveBrush;
        var negColor = isLightTaskbar ? NegativeLightTaskbarBrush : NegativeBrush;

        foreach (var item in items)
        {
            _state.Quotes.TryGetValue(item.Symbol, out var quote);
            var isPos = quote?.IsPositive ?? true;
            var color = isPos ? posColor : negColor;

            // Native 2-line stacked ticker block: Symbol + Price on top, Change on bottom
            var cell = new StackPanel
            {
                Orientation = Orientation.Vertical,
                VerticalAlignment = VerticalAlignment.Center,
                Margin = new Thickness(0, 0, 22, 0)
            };

            var topLine = new StackPanel { Orientation = Orientation.Horizontal };
            topLine.Children.Add(new TextBlock
            {
                Text = item.DisplaySymbol,
                Foreground = primaryBrush,
                FontWeight = FontWeights.SemiBold,
                FontSize = 11.5
            });
            if (quote is not null)
            {
                topLine.Children.Add(new TextBlock
                {
                    Text = MarketFormatting.FormatPrice(quote.Price, quote.Currency, true, lang),
                    Foreground = secondaryBrush,
                    FontSize = 10.5,
                    Margin = new Thickness(5, 0.5, 0, 0)
                });
            }
            cell.Children.Add(topLine);

            var bottomLine = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 1, 0, 0) };
            bottomLine.Children.Add(new Ellipse { Width = 5, Height = 5, Fill = color, Margin = new Thickness(0, 0, 4, 0), VerticalAlignment = VerticalAlignment.Center });
            bottomLine.Children.Add(new TextBlock
            {
                Text = quote is not null ? (isPos ? "▲ " : "▼ ") + MarketFormatting.FormatPercent(quote.ChangePercent, true, lang) : "—",
                Foreground = color,
                FontWeight = FontWeights.Bold,
                FontSize = 10
            });
            cell.Children.Add(bottomLine);

            panel.Children.Add(cell);
        }
    }

    private void TickMarquee()
    {
        if (MarqueeCanvas.Visibility != Visibility.Visible || _marqueeStripWidth <= 10) return;
        double speedPxPerFrame = Math.Max(16.0, _state.Settings.MarqueeSpeed) * 0.016;
        _marqueeOffset = (_marqueeOffset + speedPxPerFrame) % _marqueeStripWidth;
        Canvas.SetLeft(MarqueeStrip1, -_marqueeOffset);
        Canvas.SetLeft(MarqueeStrip2, _marqueeStripWidth - _marqueeOffset);
    }

    // MARK: - Banners

    private void RenderAlertBanner()
    {
        var alert = _state.ActiveAlert;
        if (alert is null) return;
        var color = alert.IsPositive ? PositiveBrush : NegativeBrush;
        BannerIconCircle.Background = new SolidColorBrush(Color.FromArgb(40, color.Color.R, color.Color.G, color.Color.B));
        BannerIconText.Text = alert.IsPositive ? "▲" : "▼";
        BannerIconText.Foreground = color;
        BannerTagBorder.Background = color;
        BannerTagText.Text = _state.T("ALARM", "ALERT");
        BannerTagText.Foreground = Brushes.Black;
        BannerSubtitleText.Text = alert.Title;
        BannerBodyText.Text = alert.Message;
        BannerRightValue.Text = MarketFormatting.FormatPrice(alert.Price, alert.Currency, false, _state.Lang);
        BannerDismissBtn.Content = _state.T("Kapat", "Dismiss");
    }

    private void RenderNewsBanner()
    {
        var news = _state.ActiveNews;
        if (news is null) return;
        BannerIconCircle.Background = new SolidColorBrush(Color.FromArgb(44, 82, 158, 255));
        BannerIconText.Text = "N";
        BannerIconText.Foreground = AccentBrush;
        BannerTagBorder.Background = GoldBrush;
        BannerTagText.Text = _state.T("ÖNEMLİ HABER", "BREAKING NEWS");
        BannerTagText.Foreground = Brushes.Black;
        BannerSubtitleText.Text = string.IsNullOrWhiteSpace(news.RelatedSymbol) ? news.Publisher : $"{news.Publisher} · {news.RelatedSymbol}";
        BannerBodyText.Text = news.Title;
        BannerRightValue.Text = "↗";
        BannerDismissBtn.Content = _state.T("Kapat", "Dismiss");
    }

    // MARK: - Expanded Panel

    private void RenderExpanded()
    {
        var lang = _state.Lang;

        TabButtonsPanel.Children.Clear();
        var tabs = new (IslandTab Tab, string Label)[]
        {
            (IslandTab.Portfolio, _state.T("Portföy", "Portfolio")),
            (IslandTab.Watchlist, _state.T("Takip", "Watchlist")),
            (IslandTab.News, _state.T("Haberler", "News")),
            (IslandTab.Alerts, _state.T("Alarmlar", "Alerts"))
        };
        foreach (var (tab, label) in tabs)
        {
            bool active = _state.DetailSymbol is null && _state.SelectedTab == tab;
            var btn = new Button
            {
                Content = label,
                Background = active ? Brushes.White : Brushes.Transparent,
                Foreground = active ? Brushes.Black : new SolidColorBrush(Color.FromRgb(196, 196, 206)),
                FontWeight = FontWeights.SemiBold,
                FontSize = 10.5,
                Padding = new Thickness(10, 4, 10, 4),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            btn.Click += (_, _) =>
            {
                _state.DetailSymbol = null;
                _state.SelectedTab = tab;
                _state.NotifyStateChanged();
            };
            TabButtonsPanel.Children.Add(btn);
        }

        QuickModePanel.Children.Clear();
        var quickModes = new (CompactDisplayMode Mode, string Label)[]
        {
            (CompactDisplayMode.PortfolioSummary, _state.T("Portföy", "Portfolio")),
            (CompactDisplayMode.Watchlist, _state.T("Takip", "Watchlist")),
            (CompactDisplayMode.PopularMarkets, _state.T("Popüler", "Popular")),
            (CompactDisplayMode.PinnedAsset, _state.T("Sabit", "Pinned"))
        };
        foreach (var (m, label) in quickModes)
        {
            bool sel = _state.Settings.CompactMode == m;
            var chip = new Button
            {
                Content = label,
                Background = sel ? AccentBrush : new SolidColorBrush(Color.FromArgb(20, 255, 255, 255)),
                Foreground = sel ? Brushes.White : SubtleBrush,
                FontSize = 9.5,
                FontWeight = FontWeights.Bold,
                Padding = new Thickness(8, 2.5, 8, 2.5),
                Margin = new Thickness(0, 0, 5, 0),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            chip.Click += (_, _) =>
            {
                _state.Settings.CompactMode = m;
                _state.SaveSettings(relayout: true, refreshData: m == CompactDisplayMode.PopularMarkets);
            };
            QuickModePanel.Children.Add(chip);
        }

        QuickFlowPanel.Children.Clear();
        if (_state.Settings.CompactMode.UsesListFlow())
        {
            var flows = new (ListTransitionStyle Style, string Glyph)[]
            {
                (ListTransitionStyle.Fade, "✦"),
                (ListTransitionStyle.Marquee, "⇄"),
                (ListTransitionStyle.TopMover, "⚡")
            };
            foreach (var (st, glyph) in flows)
            {
                bool sel = _state.Settings.ListTransitionStyle == st;
                var b = new Button
                {
                    Content = glyph,
                    ToolTip = st.Title(lang),
                    Background = sel ? GoldBrush : new SolidColorBrush(Color.FromArgb(22, 255, 255, 255)),
                    Foreground = sel ? Brushes.Black : SubtleBrush,
                    FontSize = 10,
                    FontWeight = FontWeights.Bold,
                    Width = 24,
                    Height = 20,
                    Margin = new Thickness(3, 0, 0, 0),
                    BorderThickness = new Thickness(0),
                    Cursor = Cursors.Hand
                };
                b.Click += (_, _) =>
                {
                    _state.Settings.ListTransitionStyle = st;
                    _state.SaveSettings(relayout: true);
                };
                QuickFlowPanel.Children.Add(b);
            }
        }

        ExpandedContentPanel.Children.Clear();
        if (!string.IsNullOrEmpty(_state.DetailSymbol))
            BuildAssetDetail(_state.DetailSymbol);
        else if (_state.SelectedTab == IslandTab.Portfolio)
            BuildPortfolioTab();
        else if (_state.SelectedTab == IslandTab.Watchlist)
            BuildWatchlistTab();
        else if (_state.SelectedTab == IslandTab.News)
            BuildNewsTab();
        else
            BuildAlertsTab();

        if (_state.Quotes.TryGetValue(PopularSymbols.UsdTrySymbol, out var usd))
            FooterFxText.Text = $"USD/TRY {MarketFormatting.FormatPrice(usd.Price, AssetCurrency.TRY, false, lang)}";
        else
            FooterFxText.Text = "USD/TRY —";

        if (_state.IsUsingDelayedData)
        {
            FooterProviderBtn.Content = _state.T("⏱ ~15dk Gecikmeli · API Ekle", "⏱ ~15m Delayed · Add API");
            FooterProviderBtn.Foreground = GoldBrush;
            FooterProviderBtn.Background = new SolidColorBrush(Color.FromArgb(36, 245, 194, 61));
        }
        else
        {
            FooterProviderBtn.Content = $"● {_state.Settings.DataProvider.ShortBadge(lang)}";
            FooterProviderBtn.Foreground = PositiveBrush;
            FooterProviderBtn.Background = new SolidColorBrush(Color.FromArgb(36, 46, 214, 122));
        }

        FooterUpdatedText.Text = _state.LastUpdated.HasValue
            ? $"{_state.T("Güncel", "Updated")}: {_state.LastUpdated.Value:HH:mm}"
            : "";
    }

    private void BuildPortfolioTab()
    {
        var summary = _state.PortfolioSummary;
        var lang = _state.Lang;
        bool privacy = _state.Settings.PrivacyMode;

        var hero = new Border
        {
            Background = CardBgBrush,
            BorderBrush = new SolidColorBrush(Color.FromArgb(26, 255, 255, 255)),
            BorderThickness = new Thickness(1),
            CornerRadius = new CornerRadius(12),
            Padding = new Thickness(12),
            Margin = new Thickness(0, 0, 0, 10)
        };
        var heroStack = new StackPanel();

        var topRow = new Grid();
        topRow.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        topRow.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var valStack = new StackPanel();
        valStack.Children.Add(new TextBlock { Text = _state.T("TOPLAM PORTFÖY", "TOTAL PORTFOLIO"), Foreground = SubtleBrush, FontSize = 9.5, FontWeight = FontWeights.Bold });
        valStack.Children.Add(new TextBlock
        {
            Text = privacy ? MarketFormatting.MaskedCurrency(summary.BaseCurrency) : MarketFormatting.FormatPrice(summary.TotalValue, summary.BaseCurrency, false, lang),
            Foreground = Brushes.White,
            FontSize = 23,
            FontWeight = FontWeights.Bold,
            Margin = new Thickness(0, 2, 0, 6)
        });
        Grid.SetColumn(valStack, 0);
        topRow.Children.Add(valStack);

        var curBtn = new Button
        {
            Content = _state.Settings.BaseCurrency == AssetCurrency.TRY ? "₺ TRY" : "$ USD",
            Background = new SolidColorBrush(Color.FromArgb(30, 255, 255, 255)),
            Foreground = Brushes.White,
            FontWeight = FontWeights.Bold,
            FontSize = 10.5,
            Padding = new Thickness(10, 4, 10, 4),
            BorderThickness = new Thickness(0),
            VerticalAlignment = VerticalAlignment.Top,
            Cursor = Cursors.Hand
        };
        curBtn.Click += (_, _) =>
        {
            _state.Settings.BaseCurrency = _state.Settings.BaseCurrency == AssetCurrency.TRY ? AssetCurrency.USD : AssetCurrency.TRY;
            _state.SaveSettings();
        };
        Grid.SetColumn(curBtn, 1);
        topRow.Children.Add(curBtn);
        heroStack.Children.Add(topRow);

        var pnlGrid = new Grid { Margin = new Thickness(0, 2, 0, 0) };
        pnlGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        pnlGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(8) });
        pnlGrid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var dailyChip = MakePnlBadge(_state.T("Günlük", "Daily"), privacy ? "•••" : MarketFormatting.FormatSignedPrice(summary.DailyPnL, summary.BaseCurrency, true, lang), MarketFormatting.FormatPercent(summary.DailyPnLPercent, true, lang), summary.IsDailyPositive);
        var totalChip = MakePnlBadge(_state.T("Toplam K/Z", "Total P&L"), privacy ? "•••" : MarketFormatting.FormatSignedPrice(summary.TotalPnL, summary.BaseCurrency, true, lang), MarketFormatting.FormatPercent(summary.TotalPnLPercent, true, lang), summary.IsTotalPositive);
        Grid.SetColumn(dailyChip, 0);
        Grid.SetColumn(totalChip, 2);
        pnlGrid.Children.Add(dailyChip);
        pnlGrid.Children.Add(totalChip);
        heroStack.Children.Add(pnlGrid);

        hero.Child = heroStack;
        ExpandedContentPanel.Children.Add(hero);

        if (summary.Positions.Count == 0)
        {
            var empty = new StackPanel { HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 28, 0, 12) };
            empty.Children.Add(new TextBlock { Text = _state.T("Portföyünde henüz pozisyon yok", "No positions in your portfolio yet"), Foreground = SubtleBrush, FontSize = 12, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 0, 0, 10) });
            var addBtn = new Button
            {
                Content = _state.T("Pozisyon Ekle", "Add Position"),
                Background = AccentBrush,
                Foreground = Brushes.White,
                FontWeight = FontWeights.SemiBold,
                Padding = new Thickness(14, 6, 14, 6),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            addBtn.Click += (_, _) => { _state.CollapseIsland(); _state.RequestOpenManagement(0); };
            empty.Children.Add(addBtn);
            ExpandedContentPanel.Children.Add(empty);
            return;
        }

        foreach (var pos in summary.Positions)
        {
            _state.Quotes.TryGetValue(pos.Position.Symbol, out var q);
            var row = MakeAssetRow(
                symbol: pos.Position.Symbol,
                displaySymbol: pos.Position.DisplaySymbol,
                subtitle: $"{MarketFormatting.FormatQuantity(pos.Position.Quantity, lang)} · {MarketFormatting.FormatPrice(pos.CurrentPrice, pos.Position.Currency, false, lang)}",
                categoryHex: pos.Position.Category.ColorHex(),
                sparkline: q?.Sparkline ?? new List<double>(),
                rightPrimary: privacy ? MarketFormatting.MaskedCurrency(summary.BaseCurrency) : MarketFormatting.FormatPrice(pos.CurrentValueBase, summary.BaseCurrency, true, lang),
                rightPercent: pos.DailyPnLPercent,
                showPin: false
            );
            ExpandedContentPanel.Children.Add(row);
        }
    }

    private void BuildWatchlistTab()
    {
        var lang = _state.Lang;
        var filterRow = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 8) };

        void AddFilter(string text, MarketCategory? cat)
        {
            bool sel = _state.SelectedCategoryFilter == cat;
            var b = new Button
            {
                Content = text,
                Background = sel ? Brushes.White : new SolidColorBrush(Color.FromArgb(20, 255, 255, 255)),
                Foreground = sel ? Brushes.Black : SubtleBrush,
                FontSize = 10,
                FontWeight = FontWeights.SemiBold,
                Padding = new Thickness(9, 3, 9, 3),
                Margin = new Thickness(0, 0, 5, 0),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            b.Click += (_, _) => { _state.SelectedCategoryFilter = cat; _state.NotifyStateChanged(); };
            filterRow.Children.Add(b);
        }

        AddFilter(_state.T("Tümü", "All"), null);
        foreach (var cat in Enum.GetValues<MarketCategory>())
            AddFilter(cat.ShortTitle(lang), cat);

        var plusBtn = new Button
        {
            Content = "+",
            Background = AccentBrush,
            Foreground = Brushes.White,
            FontWeight = FontWeights.Bold,
            Width = 24,
            Height = 22,
            Margin = new Thickness(6, 0, 0, 0),
            BorderThickness = new Thickness(0),
            Cursor = Cursors.Hand
        };
        plusBtn.Click += (_, _) => { _state.CollapseIsland(); _state.RequestOpenManagement(1); };
        filterRow.Children.Add(plusBtn);
        ExpandedContentPanel.Children.Add(filterRow);

        var list = _state.SelectedCategoryFilter.HasValue
            ? _state.Watchlist.Where(w => w.Category == _state.SelectedCategoryFilter.Value).ToList()
            : _state.Watchlist;

        foreach (var item in list)
        {
            _state.Quotes.TryGetValue(item.Symbol, out var q);
            var row = MakeAssetRow(
                symbol: item.Symbol,
                displaySymbol: item.DisplaySymbol,
                subtitle: item.Name,
                categoryHex: item.Category.ColorHex(),
                sparkline: q?.Sparkline ?? new List<double>(),
                rightPrimary: q is not null ? MarketFormatting.FormatPrice(q.Price, q.Currency, false, lang) : "—",
                rightPercent: q?.ChangePercent ?? 0,
                showPin: true
            );
            ExpandedContentPanel.Children.Add(row);
        }
    }

    private void BuildNewsTab()
    {
        var head = new Grid { Margin = new Thickness(0, 0, 0, 8) };
        head.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        head.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var info = new StackPanel();
        info.Children.Add(new TextBlock { Text = _state.T("Önemli Piyasa Haberleri", "Market News"), Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 12 });
        info.Children.Add(new TextBlock { Text = string.Join(", ", _state.Settings.EnabledNewsSources.Select(s => s.Title())), Foreground = SubtleBrush, FontSize = 9.5 });
        Grid.SetColumn(info, 0);
        head.Children.Add(info);

        var refBtn = new Button
        {
            Content = "↻",
            Background = new SolidColorBrush(Color.FromArgb(24, 255, 255, 255)),
            Foreground = Brushes.White,
            Width = 26,
            Height = 24,
            BorderThickness = new Thickness(0),
            Cursor = Cursors.Hand
        };
        refBtn.Click += async (_, _) => await _state.RefreshNewsAsync(false);
        Grid.SetColumn(refBtn, 1);
        head.Children.Add(refBtn);
        ExpandedContentPanel.Children.Add(head);

        if (_state.NewsItems.Count == 0)
        {
            ExpandedContentPanel.Children.Add(new TextBlock
            {
                Text = _state.T("Haber akışı yükleniyor...", "Loading market news..."),
                Foreground = SubtleBrush,
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 28, 0, 0)
            });
            return;
        }

        foreach (var item in _state.NewsItems.Take(12))
        {
            var card = new Border
            {
                Background = CardBgBrush,
                CornerRadius = new CornerRadius(9),
                Padding = new Thickness(10, 8, 10, 8),
                Margin = new Thickness(0, 0, 0, 6),
                Cursor = Cursors.Hand
            };
            card.MouseLeftButtonUp += (_, _) => _state.OpenUrl(item.Link);

            var st = new StackPanel();
            var meta = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 3) };
            if (item.IsImportant)
            {
                var badge = new Border { Background = GoldBrush, CornerRadius = new CornerRadius(5), Padding = new Thickness(5, 1, 5, 1), Margin = new Thickness(0, 0, 6, 0) };
                badge.Child = new TextBlock { Text = _state.T("ÖNEMLİ", "BREAKING"), Foreground = Brushes.Black, FontSize = 8.5, FontWeight = FontWeights.Bold };
                meta.Children.Add(badge);
            }
            meta.Children.Add(new TextBlock { Text = $"{item.Publisher} · {item.PublishedAt.ToLocalTime():HH:mm}", Foreground = SubtleBrush, FontSize = 9.5 });
            st.Children.Add(meta);
            st.Children.Add(new TextBlock { Text = item.Title, Foreground = Brushes.White, FontSize = 11, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap });

            card.Child = st;
            ExpandedContentPanel.Children.Add(card);
        }
    }

    private void BuildAlertsTab()
    {
        var head = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        head.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        head.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var left = new StackPanel();
        left.Children.Add(new TextBlock { Text = _state.T("Fiyat & Hareket Alarmları", "Price & Move Alerts"), Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 12 });
        left.Children.Add(new TextBlock
        {
            Text = _state.Settings.AutoMoveAlertPercent > 0
                ? $"{_state.T("Otomatik sert hareket eşiği", "Auto sharp-move threshold")}: ±{_state.Settings.AutoMoveAlertPercent:0.0}%"
                : _state.T("Otomatik sert hareket kapalı", "Auto sharp-move alerts off"),
            Foreground = SubtleBrush,
            FontSize = 9.5
        });
        Grid.SetColumn(left, 0);
        head.Children.Add(left);

        var newBtn = new Button
        {
            Content = $"+ {_state.T("Yeni", "New")}",
            Background = AccentBrush,
            Foreground = Brushes.White,
            FontWeight = FontWeights.SemiBold,
            FontSize = 10.5,
            Padding = new Thickness(10, 4, 10, 4),
            BorderThickness = new Thickness(0),
            Cursor = Cursors.Hand
        };
        newBtn.Click += (_, _) => { _state.CollapseIsland(); _state.RequestOpenManagement(2); };
        Grid.SetColumn(newBtn, 1);
        head.Children.Add(newBtn);
        ExpandedContentPanel.Children.Add(head);

        if (_state.Alerts.Count == 0)
        {
            ExpandedContentPanel.Children.Add(new TextBlock
            {
                Text = _state.T("Henüz özel fiyat alarmı yok.", "No custom price alerts yet."),
                Foreground = SubtleBrush,
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(0, 28, 0, 0)
            });
            return;
        }

        foreach (var alert in _state.Alerts)
        {
            var card = new Border { Background = CardBgBrush, CornerRadius = new CornerRadius(9), Padding = new Thickness(10, 7, 10, 7), Margin = new Thickness(0, 0, 0, 6) };
            var g = new Grid();
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
            g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

            var badge = new TextBlock { Text = alert.Condition.ShortBadge(), Foreground = GoldBrush, FontWeight = FontWeights.Bold, FontSize = 12, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 10, 0) };
            Grid.SetColumn(badge, 0);
            g.Children.Add(badge);

            var meta = _state.GetAssetMeta(alert.Symbol);
            var targetStr = alert.Condition.IsPercentage()
                ? $"{alert.Threshold:0.0}%"
                : MarketFormatting.FormatPrice(alert.Threshold, meta.Currency, false, _state.Lang);
            var info = new StackPanel();
            info.Children.Add(new TextBlock { Text = alert.DisplaySymbol, Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 11.5 });
            info.Children.Add(new TextBlock { Text = $"{alert.Condition.Title(_state.Lang)} · {targetStr}", Foreground = SubtleBrush, FontSize = 9.5 });
            Grid.SetColumn(info, 1);
            g.Children.Add(info);

            var delBtn = new Button { Content = "✕", Background = Brushes.Transparent, Foreground = SubtleBrush, BorderThickness = new Thickness(0), Cursor = Cursors.Hand };
            delBtn.Click += (_, _) => _state.DeleteAlert(alert.Id);
            Grid.SetColumn(delBtn, 2);
            g.Children.Add(delBtn);

            card.Child = g;
            ExpandedContentPanel.Children.Add(card);
        }
    }

    private void BuildAssetDetail(string symbol)
    {
        var meta = _state.GetAssetMeta(symbol);
        _state.Quotes.TryGetValue(symbol, out var q);
        var lang = _state.Lang;
        bool isPos = q?.IsPositive ?? true;
        var color = isPos ? PositiveBrush : NegativeBrush;

        var top = new Grid { Margin = new Thickness(0, 0, 0, 10) };
        top.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        top.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        top.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var backBtn = new Button
        {
            Content = $"← {_state.T("Geri", "Back")}",
            Background = new SolidColorBrush(Color.FromArgb(24, 255, 255, 255)),
            Foreground = Brushes.White,
            FontSize = 10.5,
            Padding = new Thickness(9, 4, 9, 4),
            BorderThickness = new Thickness(0),
            Cursor = Cursors.Hand,
            Margin = new Thickness(0, 0, 10, 0)
        };
        backBtn.Click += (_, _) => _state.CloseDetail();
        Grid.SetColumn(backBtn, 0);
        top.Children.Add(backBtn);

        var titleStack = new StackPanel();
        titleStack.Children.Add(new TextBlock { Text = meta.Display, Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 13 });
        titleStack.Children.Add(new TextBlock { Text = meta.Name, Foreground = SubtleBrush, FontSize = 10 });
        Grid.SetColumn(titleStack, 1);
        top.Children.Add(titleStack);

        if (q is not null)
        {
            var priceStack = new StackPanel { HorizontalAlignment = HorizontalAlignment.Right };
            priceStack.Children.Add(new TextBlock { Text = MarketFormatting.FormatPrice(q.Price, q.Currency, false, lang), Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 14.5, HorizontalAlignment = HorizontalAlignment.Right });
            priceStack.Children.Add(new TextBlock { Text = MarketFormatting.FormatPercent(q.ChangePercent, true, lang), Foreground = color, FontWeight = FontWeights.Bold, FontSize = 10.5, HorizontalAlignment = HorizontalAlignment.Right });
            Grid.SetColumn(priceStack, 2);
            top.Children.Add(priceStack);
        }
        ExpandedContentPanel.Children.Add(top);

        var chartCard = new Border { Background = CardBgBrush, CornerRadius = new CornerRadius(11), Padding = new Thickness(12), Margin = new Thickness(0, 0, 0, 10) };
        var chartStack = new StackPanel();

        var ranges = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(0, 0, 0, 8) };
        foreach (var r in Enum.GetValues<ChartRange>())
        {
            bool sel = _state.DetailRange == r;
            var rb = new Button
            {
                Content = r.Label(),
                Background = sel ? Brushes.White : new SolidColorBrush(Color.FromArgb(20, 255, 255, 255)),
                Foreground = sel ? Brushes.Black : SubtleBrush,
                FontWeight = FontWeights.Bold,
                FontSize = 9.5,
                Padding = new Thickness(8, 2.5, 8, 2.5),
                Margin = new Thickness(0, 0, 5, 0),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            rb.Click += async (_, _) => await _state.SelectDetailRangeAsync(r);
            ranges.Children.Add(rb);
        }
        chartStack.Children.Add(ranges);
        chartStack.Children.Add(new SparklineControl
        {
            Points = _state.DetailSparkline.Count > 0 ? _state.DetailSparkline : (q?.Sparkline ?? new List<double>()),
            IsPositive = isPos,
            Height = 86,
            ShowAreaFill = true
        });
        chartCard.Child = chartStack;
        ExpandedContentPanel.Children.Add(chartCard);

        var actions = new Grid();
        actions.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        actions.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(6) });
        actions.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });

        var pinBtn = new Button
        {
            Content = _state.T("Ada'ya Sabitle", "Pin to Bar"),
            Background = new SolidColorBrush(Color.FromArgb(26, 255, 255, 255)),
            Foreground = Brushes.White,
            FontWeight = FontWeights.SemiBold,
            Padding = new Thickness(8, 6, 8, 6),
            BorderThickness = new Thickness(0),
            Cursor = Cursors.Hand
        };
        pinBtn.Click += (_, _) =>
        {
            _state.PinSymbol(symbol);
            _state.Settings.CompactMode = CompactDisplayMode.PinnedAsset;
            _state.SaveSettings(relayout: true);
        };
        Grid.SetColumn(pinBtn, 0);
        actions.Children.Add(pinBtn);

        var portBtn = new Button
        {
            Content = _state.T("Portföye Ekle", "Add to Portfolio"),
            Background = AccentBrush,
            Foreground = Brushes.White,
            FontWeight = FontWeights.SemiBold,
            Padding = new Thickness(8, 6, 8, 6),
            BorderThickness = new Thickness(0),
            Cursor = Cursors.Hand
        };
        portBtn.Click += (_, _) => { _state.CollapseIsland(); _state.RequestOpenManagement(0); };
        Grid.SetColumn(portBtn, 2);
        actions.Children.Add(portBtn);
        ExpandedContentPanel.Children.Add(actions);
    }

    private Border MakePnlBadge(string label, string amount, string pct, bool isPos)
    {
        var color = isPos ? PositiveBrush : NegativeBrush;
        var b = new Border
        {
            Background = new SolidColorBrush(Color.FromArgb(28, color.Color.R, color.Color.G, color.Color.B)),
            CornerRadius = new CornerRadius(8),
            Padding = new Thickness(8, 5, 8, 5)
        };
        var g = new Grid();
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        g.Children.Add(new TextBlock { Text = label, Foreground = SubtleBrush, FontSize = 9.5 });
        var right = new TextBlock { Text = $"{amount}  {pct}", Foreground = color, FontWeight = FontWeights.Bold, FontSize = 10, HorizontalAlignment = HorizontalAlignment.Right };
        Grid.SetColumn(right, 2);
        g.Children.Add(right);
        b.Child = g;
        return b;
    }

    private Border MakeAssetRow(string symbol, string displaySymbol, string subtitle, string categoryHex, List<double> sparkline, string rightPrimary, double rightPercent, bool showPin)
    {
        var isPos = rightPercent >= 0;
        var color = isPos ? PositiveBrush : NegativeBrush;
        var catColor = (Color)ColorConverter.ConvertFromString(categoryHex);

        var card = new Border
        {
            Background = CardBgBrush,
            CornerRadius = new CornerRadius(9),
            Padding = new Thickness(10, 7, 10, 7),
            Margin = new Thickness(0, 0, 0, 5),
            Cursor = Cursors.Hand
        };

        var g = new Grid();
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(58) });
        g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(84) });
        if (showPin) g.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var bar = new Border { Width = 3, Height = 24, CornerRadius = new CornerRadius(1.5), Background = new SolidColorBrush(catColor), Margin = new Thickness(0, 0, 9, 0) };
        Grid.SetColumn(bar, 0);
        g.Children.Add(bar);

        var left = new StackPanel { VerticalAlignment = VerticalAlignment.Center };
        left.Children.Add(new TextBlock { Text = displaySymbol, Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 11.5 });
        left.Children.Add(new TextBlock { Text = subtitle, Foreground = SubtleBrush, FontSize = 9.5, TextTrimming = TextTrimming.CharacterEllipsis });
        Grid.SetColumn(left, 1);
        g.Children.Add(left);

        var spark = new SparklineControl { Points = sparkline, IsPositive = isPos, Height = 20, ShowAreaFill = false, Margin = new Thickness(4, 0, 6, 0), VerticalAlignment = VerticalAlignment.Center };
        Grid.SetColumn(spark, 2);
        g.Children.Add(spark);

        var right = new StackPanel { HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Center };
        right.Children.Add(new TextBlock { Text = rightPrimary, Foreground = Brushes.White, FontWeight = FontWeights.Bold, FontSize = 11, HorizontalAlignment = HorizontalAlignment.Right });
        right.Children.Add(new TextBlock { Text = MarketFormatting.FormatPercent(rightPercent, true, _state.Lang), Foreground = color, FontWeight = FontWeights.Bold, FontSize = 9.5, HorizontalAlignment = HorizontalAlignment.Right });
        Grid.SetColumn(right, 3);
        g.Children.Add(right);

        if (showPin)
        {
            bool pinned = string.Equals(_state.Settings.PinnedSymbol, symbol, StringComparison.OrdinalIgnoreCase);
            var pinBtn = new Button
            {
                Content = "📌",
                Background = Brushes.Transparent,
                Foreground = pinned ? GoldBrush : SubtleBrush,
                FontSize = 10,
                Margin = new Thickness(6, 0, 0, 0),
                BorderThickness = new Thickness(0),
                Cursor = Cursors.Hand
            };
            pinBtn.Click += (_, e) => { e.Handled = true; _state.PinSymbol(symbol); };
            Grid.SetColumn(pinBtn, 4);
            g.Children.Add(pinBtn);
        }

        card.Child = g;
        card.MouseLeftButtonUp += async (_, _) => await _state.OpenDetailAsync(symbol);
        return card;
    }

    // MARK: - Pointer & Keyboard Events

    private void Window_MouseEnter(object sender, MouseEventArgs e)
    {
        _isPointerOver = true;
        _hoverCloseTimer.Stop();

        // Subtle Windows 11 native hover tint on transparent taskbar pill
        if (_state.Presentation == IslandPresentationState.Compact && !IsTopNotchMode)
        {
            IslandShell.Background = new SolidColorBrush(
                TaskbarInterop.IsWindowsTaskbarLightTheme()
                    ? Color.FromArgb(18, 0, 0, 0)
                    : Color.FromArgb(20, 255, 255, 255));
        }

        if (_state.Presentation == IslandPresentationState.Compact && (_state.Settings.HoverToExpand || IsTopNotchMode))
        {
            _hoverOpenTimer.Interval = TimeSpan.FromMilliseconds(Math.Clamp(_state.Settings.HoverDelayMs, 60, 450));
            _hoverOpenTimer.Start();
        }
    }

    private void Window_MouseLeave(object sender, MouseEventArgs e)
    {
        _isPointerOver = false;
        _hoverOpenTimer.Stop();

        if (_state.Presentation == IslandPresentationState.Compact && !IsTopNotchMode)
        {
            IslandShell.Background = TransparentHitBrush;
        }

        if (_state.Presentation == IslandPresentationState.Expanded)
        {
            _hoverCloseTimer.Interval = TimeSpan.FromMilliseconds(320);
            _hoverCloseTimer.Start();
        }
    }

    private void Window_PreviewKeyDown(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Escape && _state.Presentation == IslandPresentationState.Expanded)
            _state.CollapseIsland();
    }

    private void IslandShell_MouseLeftButtonUp(object sender, MouseButtonEventArgs e)
    {
        if (_state.Presentation == IslandPresentationState.Compact)
        {
            _state.ExpandIsland();
        }
        else if (_state.Presentation == IslandPresentationState.LiveNews && _state.ActiveNews is not null)
        {
            _state.OpenUrl(_state.ActiveNews.Link);
            _state.DismissBanner();
        }
        else if (_state.Presentation == IslandPresentationState.LiveAlert && _state.ActiveAlert is not null)
        {
            var sym = _state.ActiveAlert.Symbol;
            _state.ExpandIsland(IslandTab.Watchlist);
            _ = _state.OpenDetailAsync(sym);
        }
    }

    private void BannerDismissBtn_Click(object sender, RoutedEventArgs e)
    {
        e.Handled = true;
        _state.DismissBanner();
    }

    private void PrivacyBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.Settings.PrivacyMode = !_state.Settings.PrivacyMode;
        _state.SaveSettings();
    }

    private void WizardBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.CollapseIsland();
        _state.RequestOpenOnboarding();
    }

    private async void RefreshBtn_Click(object sender, RoutedEventArgs e) => await _state.RefreshMarketDataAsync();

    private void SettingsBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.CollapseIsland();
        _state.RequestOpenManagement(0);
    }

    private void FooterProviderBtn_Click(object sender, RoutedEventArgs e)
    {
        _state.CollapseIsland();
        _state.RequestOpenManagement(3);
    }
}

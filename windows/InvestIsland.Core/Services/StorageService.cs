using System.Text.Json;
using InvestIsland.Core.Models;

namespace InvestIsland.Core.Services;

public sealed class PersistedAppData
{
    public List<WatchlistItem> Watchlist { get; set; } = new();
    public List<PortfolioPosition> Portfolio { get; set; } = new();
    public List<PriceAlert> Alerts { get; set; } = new();
    public AppSettings Settings { get; set; } = new();
}

public sealed class StorageService
{
    public string BaseDirectory { get; }

    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        WriteIndented = true,
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        PropertyNameCaseInsensitive = true
    };

    public StorageService(string? baseDirectory = null)
    {
        if (!string.IsNullOrWhiteSpace(baseDirectory))
        {
            BaseDirectory = baseDirectory;
        }
        else
        {
            var appData = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
            BaseDirectory = Path.Combine(appData, "InvestIsland");
        }
    }

    private string WatchlistPath => Path.Combine(BaseDirectory, "watchlist.json");
    private string PortfolioPath => Path.Combine(BaseDirectory, "portfolio.json");
    private string AlertsPath => Path.Combine(BaseDirectory, "alerts.json");
    private string SettingsPath => Path.Combine(BaseDirectory, "settings.json");

    public PersistedAppData LoadAll()
    {
        Directory.CreateDirectory(BaseDirectory);
        var settings = Load<AppSettings>(SettingsPath) ?? new AppSettings();
        if (settings.EnabledNewsSources is null || settings.EnabledNewsSources.Count == 0)
        {
            settings.EnabledNewsSources = new() { NewsSource.BloombergHT, NewsSource.InvestingTR, NewsSource.YahooFinance };
        }
        return new PersistedAppData
        {
            Watchlist = Load<List<WatchlistItem>>(WatchlistPath) ?? PopularSymbols.CreateStarterWatchlist(),
            Portfolio = Load<List<PortfolioPosition>>(PortfolioPath) ?? new List<PortfolioPosition>(),
            Alerts = Load<List<PriceAlert>>(AlertsPath) ?? new List<PriceAlert>(),
            Settings = settings
        };
    }

    public void SaveWatchlist(List<WatchlistItem> items) => Save(WatchlistPath, items);
    public void SavePortfolio(List<PortfolioPosition> items) => Save(PortfolioPath, items);
    public void SaveAlerts(List<PriceAlert> items) => Save(AlertsPath, items);
    public void SaveSettings(AppSettings settings) => Save(SettingsPath, settings);

    private static T? Load<T>(string path) where T : class
    {
        try
        {
            if (!File.Exists(path)) return null;
            var json = File.ReadAllText(path);
            return JsonSerializer.Deserialize<T>(json, JsonOptions);
        }
        catch
        {
            return null;
        }
    }

    private void Save<T>(string path, T value)
    {
        try
        {
            Directory.CreateDirectory(BaseDirectory);
            var json = JsonSerializer.Serialize(value, JsonOptions);
            var tmp = path + ".tmp";
            File.WriteAllText(tmp, json);
            File.Move(tmp, path, overwrite: true);
        }
        catch
        {
            // Ignore transient IO failures
        }
    }
}

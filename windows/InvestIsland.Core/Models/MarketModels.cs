using System.Text.Json.Serialization;
using InvestIsland.Core.Services;

namespace InvestIsland.Core.Models;

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum MarketCategory
{
    Bist,
    Us,
    Crypto,
    ForexCommodity
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum AssetCurrency
{
    TRY,
    USD,
    EUR
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum ChartRange
{
    Day,
    Week,
    Month
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum AlertCondition
{
    PriceAbove,
    PriceBelow,
    PercentMoveUp,
    PercentMoveDown,
    PercentMoveEither
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum CompactDisplayMode
{
    PortfolioSummary,
    Watchlist,
    PopularMarkets,
    PinnedAsset,
    Minimal
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum ListTransitionStyle
{
    Fade,
    Marquee,
    TopMover
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum TopMoverDirection
{
    BiggestMove,
    TopGainer,
    TopLoser
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum TaskbarDockPosition
{
    TaskbarRight,
    TaskbarLeft,
    TopCenter
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum AppTheme
{
    System,
    Dark,
    Light
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum NewsScope
{
    MyAssets,
    MyAssetsAndMacro,
    AllMarkets
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum NewsSource
{
    BloombergHT,
    InvestingTR,
    YahooFinance,
    Cnbc,
    CoinDesk
}

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum MarketDataProvider
{
    YahooFree,
    TwelveData,
    Finnhub,
    AlphaVantage
}

public static class EnumDisplayExtensions
{
    public static string Symbol(this AssetCurrency c) => c switch
    {
        AssetCurrency.TRY => "₺",
        AssetCurrency.EUR => "€",
        _ => "$"
    };

    public static AssetCurrency ParseCurrency(string? code)
    {
        var upper = (code ?? "USD").Trim().ToUpperInvariant();
        return upper switch
        {
            "TRY" or "TL" => AssetCurrency.TRY,
            "EUR" => AssetCurrency.EUR,
            _ => AssetCurrency.USD
        };
    }

    public static string Title(this MarketCategory cat, ResolvedLanguage lang) => cat switch
    {
        MarketCategory.Bist => "BIST",
        MarketCategory.Us => lang.T("ABD", "US"),
        MarketCategory.Crypto => lang.T("Kripto", "Crypto"),
        MarketCategory.ForexCommodity => lang.T("Döviz & Emtia", "FX & Commodities"),
        _ => "BIST"
    };

    public static string ShortTitle(this MarketCategory cat, ResolvedLanguage lang) => cat switch
    {
        MarketCategory.Bist => "BIST",
        MarketCategory.Us => lang.T("ABD", "US"),
        MarketCategory.Crypto => lang.T("Kripto", "Crypto"),
        MarketCategory.ForexCommodity => lang.T("Döviz", "FX"),
        _ => "BIST"
    };

    public static string ColorHex(this MarketCategory cat) => cat switch
    {
        MarketCategory.Bist => "#F05C61",
        MarketCategory.Us => "#529EFF",
        MarketCategory.Crypto => "#AD7AFA",
        MarketCategory.ForexCommodity => "#F5C23D",
        _ => "#529EFF"
    };

    public static string Label(this ChartRange range) => range switch
    {
        ChartRange.Day => "1G",
        ChartRange.Week => "1H",
        ChartRange.Month => "1A",
        _ => "1G"
    };

    public static (string Range, string Interval) YahooParams(this ChartRange range) => range switch
    {
        ChartRange.Day => ("1d", "5m"),
        ChartRange.Week => ("5d", "30m"),
        ChartRange.Month => ("1mo", "1d"),
        _ => ("1d", "5m")
    };

    public static string Title(this AlertCondition cond, ResolvedLanguage lang) => cond switch
    {
        AlertCondition.PriceAbove => lang.T("Fiyat Üstüne Çıkarsa (≥)", "Price Above (≥)"),
        AlertCondition.PriceBelow => lang.T("Fiyat Altına Düşerse (≤)", "Price Below (≤)"),
        AlertCondition.PercentMoveUp => lang.T("Günlük Yükseliş (+%)", "Daily Gain (+%)"),
        AlertCondition.PercentMoveDown => lang.T("Günlük Düşüş (-%)", "Daily Drop (-%)"),
        AlertCondition.PercentMoveEither => lang.T("Sert Hareket (±%)", "Sharp Move (±%)"),
        _ => ""
    };

    public static string ShortBadge(this AlertCondition cond) => cond switch
    {
        AlertCondition.PriceAbove => "≥",
        AlertCondition.PriceBelow => "≤",
        AlertCondition.PercentMoveUp => "+%",
        AlertCondition.PercentMoveDown => "-%",
        AlertCondition.PercentMoveEither => "±%",
        _ => "!"
    };

    public static bool IsPercentage(this AlertCondition cond) =>
        cond is AlertCondition.PercentMoveUp or AlertCondition.PercentMoveDown or AlertCondition.PercentMoveEither;

    public static bool UsesListFlow(this CompactDisplayMode mode) =>
        mode is CompactDisplayMode.Watchlist or CompactDisplayMode.PopularMarkets;

    public static string Title(this CompactDisplayMode mode, ResolvedLanguage lang) => mode switch
    {
        CompactDisplayMode.PortfolioSummary => lang.T("Portföy Takip Modu", "Portfolio Mode"),
        CompactDisplayMode.Watchlist => lang.T("Takip Listesi Modu", "Watchlist Mode"),
        CompactDisplayMode.PopularMarkets => lang.T("Genel Popüler Hisseler", "Popular Markets"),
        CompactDisplayMode.PinnedAsset => lang.T("Sabitlenen Tek Varlık", "Pinned Asset"),
        CompactDisplayMode.Minimal => lang.T("Minimal (Hover'da Aç)", "Minimal (Hover to Open)"),
        _ => ""
    };

    public static string Subtitle(this CompactDisplayMode mode, ResolvedLanguage lang) => mode switch
    {
        CompactDisplayMode.PortfolioSummary => lang.T("Toplam portföy değerin ve günlük K/Z yüzdesi", "Your total portfolio value and daily P&L"),
        CompactDisplayMode.Watchlist => lang.T("Takip listendeki hisseleri seçtiğin animasyonla gösterir", "Displays your watchlist with your chosen flow"),
        CompactDisplayMode.PopularMarkets => lang.T("BIST, ABD, Kripto ve Altın/Döviz öne çıkanları", "Trending stocks, crypto, gold & FX"),
        CompactDisplayMode.PinnedAsset => lang.T("Görev çubuğuna sabitlediğin tek bir varlık", "A single favorite asset pinned to the bar"),
        CompactDisplayMode.Minimal => lang.T("Sade kapalı görünüm, imleç gelince açılır", "Minimal collapsed pill that opens on hover"),
        _ => ""
    };

    public static string Title(this ListTransitionStyle style, ResolvedLanguage lang) => style switch
    {
        ListTransitionStyle.Fade => lang.T("Teker Teker (Fade Geçiş)", "One-by-One (Fade)"),
        ListTransitionStyle.Marquee => lang.T("Kayan Ekran (Marquee)", "Scrolling Ticker (Marquee)"),
        ListTransitionStyle.TopMover => lang.T("Sadece En Yüksek Değişim", "Top Mover Only"),
        _ => ""
    };

    public static string ShortTitle(this ListTransitionStyle style, ResolvedLanguage lang) => style switch
    {
        ListTransitionStyle.Fade => "Fade",
        ListTransitionStyle.Marquee => lang.T("Kayan Bant", "Marquee"),
        ListTransitionStyle.TopMover => lang.T("En Çok Hareket", "Top Mover"),
        _ => ""
    };

    public static string Title(this TopMoverDirection dir, ResolvedLanguage lang) => dir switch
    {
        TopMoverDirection.BiggestMove => lang.T("En Sert Hareket (±%)", "Biggest Move (±%)"),
        TopMoverDirection.TopGainer => lang.T("En Çok Yükselen (+%)", "Top Gainer (+%)"),
        TopMoverDirection.TopLoser => lang.T("En Çok Düşen (-%)", "Top Loser (-%)"),
        _ => ""
    };

    public static string Title(this TaskbarDockPosition pos, ResolvedLanguage lang) => pos switch
    {
        TaskbarDockPosition.TaskbarRight => lang.T("Görev Çubuğu — Sağ (Saat Yanı)", "Taskbar — Right (Near Clock)"),
        TaskbarDockPosition.TaskbarLeft => lang.T("Görev Çubuğu — Sol", "Taskbar — Left"),
        TaskbarDockPosition.TopCenter => lang.T("Üst Orta Çentik Çıkıntısı (Mac Ada Modu)", "Top Center Notch Tab (Mac Island Style)"),
        _ => ""
    };

    public static string Title(this AppTheme theme, ResolvedLanguage lang) => theme switch
    {
        AppTheme.System => lang.T("Otomatik (Windows Teması)", "Automatic (Windows Theme)"),
        AppTheme.Dark => lang.T("Karanlık Mod", "Dark Mode"),
        AppTheme.Light => lang.T("Aydınlık Mod", "Light Mode"),
        _ => ""
    };

    public static string Title(this NewsScope scope, ResolvedLanguage lang) => scope switch
    {
        NewsScope.MyAssets => lang.T("Sadece Portföy & Takip Listem", "My Portfolio & Watchlist Only"),
        NewsScope.MyAssetsAndMacro => lang.T("Varlıklarım + Kritik Makro (Önerilen)", "My Assets + Major Macro (Recommended)"),
        NewsScope.AllMarkets => lang.T("Tüm Piyasalar (Sadece Çok Kritik)", "All Markets (Critical Only)"),
        _ => ""
    };

    public static string Title(this NewsSource src) => src switch
    {
        NewsSource.BloombergHT => "BloombergHT",
        NewsSource.InvestingTR => "Investing.com TR",
        NewsSource.YahooFinance => "Yahoo Finance",
        NewsSource.Cnbc => "CNBC Finance",
        NewsSource.CoinDesk => "CoinDesk",
        _ => "News"
    };

    public static string Subtitle(this NewsSource src, ResolvedLanguage lang) => src switch
    {
        NewsSource.BloombergHT => lang.T("Türkçe BIST, TCMB, döviz & ekonomi son dakika", "Turkish BIST, central bank, FX & economy"),
        NewsSource.InvestingTR => lang.T("Türkçe borsa, hisse, altın & küresel piyasalar", "Turkish markets, equities, gold & global news"),
        NewsSource.YahooFinance => lang.T("Takip ettiğin sembollere özel küresel haberler", "Symbol-specific global headlines"),
        NewsSource.Cnbc => lang.T("ABD borsaları, Fed ve Wall Street akışı", "US stocks, Fed & Wall Street feed"),
        NewsSource.CoinDesk => lang.T("Bitcoin, Ethereum ve kripto para haberleri", "Bitcoin, Ethereum & crypto market news"),
        _ => ""
    };

    public static string? RssUrl(this NewsSource src) => src switch
    {
        NewsSource.BloombergHT => "https://www.bloomberght.com/rss",
        NewsSource.InvestingTR => "https://tr.investing.com/rss/news.rss",
        NewsSource.Cnbc => "https://search.cnbc.com/rs/search/combinedcms/view.xml?partnerId=wrss01&id=10000664",
        NewsSource.CoinDesk => "https://www.coindesk.com/arc/outboundfeeds/rss/",
        NewsSource.YahooFinance => null,
        _ => null
    };

    public static string Title(this MarketDataProvider p, ResolvedLanguage lang) => p switch
    {
        MarketDataProvider.YahooFree => lang.T("Yahoo Finance (Ücretsiz · ~15 dk Gecikmeli)", "Yahoo Finance (Free · ~15m Delayed)"),
        MarketDataProvider.TwelveData => lang.T("Twelve Data (API Key · Gerçek Zamanlı)", "Twelve Data (API Key · Real-Time)"),
        MarketDataProvider.Finnhub => lang.T("Finnhub (API Key · Gerçek Zamanlı)", "Finnhub (API Key · Real-Time)"),
        MarketDataProvider.AlphaVantage => lang.T("Alpha Vantage (API Key · Canlı)", "Alpha Vantage (API Key · Live)"),
        _ => ""
    };

    public static string ShortBadge(this MarketDataProvider p, ResolvedLanguage lang) => p switch
    {
        MarketDataProvider.YahooFree => lang.T("~15dk Gecikmeli", "~15m Delayed"),
        MarketDataProvider.TwelveData => lang.T("Twelve Data · Canlı", "Twelve Data · Live"),
        MarketDataProvider.Finnhub => lang.T("Finnhub · Canlı", "Finnhub · Live"),
        MarketDataProvider.AlphaVantage => lang.T("Alpha Vantage · Canlı", "Alpha Vantage · Live"),
        _ => ""
    };

    public static bool RequiresApiKey(this MarketDataProvider p) => p != MarketDataProvider.YahooFree;

    public static string ApiSignupUrl(this MarketDataProvider p) => p switch
    {
        MarketDataProvider.TwelveData => "https://twelvedata.com/pricing",
        MarketDataProvider.Finnhub => "https://finnhub.io/register",
        MarketDataProvider.AlphaVantage => "https://www.alphavantage.co/support/#api-key",
        _ => "https://finance.yahoo.com"
    };
}

public sealed class WatchlistItem
{
    public string Symbol { get; set; } = "";
    public string DisplaySymbol { get; set; } = "";
    public string Name { get; set; } = "";
    public MarketCategory Category { get; set; } = MarketCategory.Us;
    public AssetCurrency Currency { get; set; } = AssetCurrency.USD;
}

public sealed class MarketQuote
{
    public string Symbol { get; set; } = "";
    public double Price { get; set; }
    public double PreviousClose { get; set; }
    public double Change => Price - PreviousClose;
    public double ChangePercent => PreviousClose > 0 ? ((Price - PreviousClose) / PreviousClose) * 100.0 : 0.0;
    public double? DayHigh { get; set; }
    public double? DayLow { get; set; }
    public AssetCurrency Currency { get; set; } = AssetCurrency.USD;
    public string MarketState { get; set; } = "REGULAR";
    public List<double> Sparkline { get; set; } = new();
    public bool IsDelayed { get; set; } = true;
    public string ProviderName { get; set; } = "Yahoo Finance";
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;

    [JsonIgnore]
    public bool IsPositive => ChangePercent >= 0;

    [JsonIgnore]
    public bool IsMarketOpen
    {
        get
        {
            var upper = (MarketState ?? "").ToUpperInvariant();
            return upper is "REGULAR" or "PRE" or "POST";
        }
    }
}

public sealed class PortfolioPosition
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Symbol { get; set; } = "";
    public string DisplaySymbol { get; set; } = "";
    public string Name { get; set; } = "";
    public MarketCategory Category { get; set; } = MarketCategory.Bist;
    public double Quantity { get; set; }
    public double AverageCost { get; set; }
    public AssetCurrency Currency { get; set; } = AssetCurrency.TRY;
    public string Notes { get; set; } = "";
}

public sealed class PriceAlert
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public string Symbol { get; set; } = "";
    public string DisplaySymbol { get; set; } = "";
    public AlertCondition Condition { get; set; } = AlertCondition.PriceAbove;
    public double Threshold { get; set; }
    public bool IsEnabled { get; set; } = true;
    public DateTime? LastTriggeredAt { get; set; }
    public string Note { get; set; } = "";
}

public sealed class TriggeredAlert
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public Guid? AlertId { get; set; }
    public string Symbol { get; set; } = "";
    public string DisplaySymbol { get; set; } = "";
    public string Title { get; set; } = "";
    public string Message { get; set; } = "";
    public bool IsPositive { get; set; }
    public double Price { get; set; }
    public double ChangePercent { get; set; }
    public AssetCurrency Currency { get; set; } = AssetCurrency.USD;
    public DateTime TriggeredAt { get; set; } = DateTime.UtcNow;
}

public sealed class MarketNewsItem
{
    public string Id { get; set; } = "";
    public string Title { get; set; } = "";
    public string Publisher { get; set; } = "";
    public string Link { get; set; } = "";
    public DateTime PublishedAt { get; set; } = DateTime.UtcNow;
    public string? RelatedSymbol { get; set; }
    public bool IsImportant { get; set; }
    public bool IsPersonalizedMatch { get; set; }
}

public sealed class SymbolSearchResult
{
    public string Symbol { get; set; } = "";
    public string DisplaySymbol { get; set; } = "";
    public string Name { get; set; } = "";
    public MarketCategory Category { get; set; } = MarketCategory.Us;
    public AssetCurrency Currency { get; set; } = AssetCurrency.USD;
    public string Exchange { get; set; } = "";

    public WatchlistItem ToWatchlistItem() => new()
    {
        Symbol = Symbol,
        DisplaySymbol = DisplaySymbol,
        Name = Name,
        Category = Category,
        Currency = Currency
    };
}

public sealed class AppSettings
{
    public CompactDisplayMode CompactMode { get; set; } = CompactDisplayMode.PortfolioSummary;
    public ListTransitionStyle ListTransitionStyle { get; set; } = ListTransitionStyle.Marquee;
    public TopMoverDirection TopMoverDirection { get; set; } = TopMoverDirection.BiggestMove;
    public double MarqueeSpeed { get; set; } = 36.0;
    public double CompactWidthOffset { get; set; } = 20.0;
    public TaskbarDockPosition DockPosition { get; set; } = TaskbarDockPosition.TaskbarRight;
    public AssetCurrency BaseCurrency { get; set; } = AssetCurrency.TRY;
    public int RefreshIntervalSeconds { get; set; } = 30;
    public int TickerRotationSeconds { get; set; } = 4;
    public bool HoverToExpand { get; set; } = true;
    public int HoverDelayMs { get; set; } = 180;
    public bool PrivacyMode { get; set; } = false;
    public bool AlertSoundEnabled { get; set; } = true;
    public double AutoMoveAlertPercent { get; set; } = 3.0;
    public bool NewsNotificationsEnabled { get; set; } = true;
    public NewsScope NewsScope { get; set; } = NewsScope.MyAssetsAndMacro;
    public string NewsFilterKeywords { get; set; } = "";
    public List<NewsSource> EnabledNewsSources { get; set; } = new()
    {
        NewsSource.BloombergHT,
        NewsSource.InvestingTR,
        NewsSource.YahooFinance
    };
    public MarketDataProvider DataProvider { get; set; } = MarketDataProvider.YahooFree;
    public string ApiKey { get; set; } = "";
    public bool IsIslandVisible { get; set; } = true;
    public string? PinnedSymbol { get; set; } = "THYAO.IS";
    public bool HasCompletedOnboarding { get; set; } = false;
    public bool LaunchAtWindowsStartup { get; set; } = false;
    public AppLanguage Language { get; set; } = AppLanguage.System;
    public AppTheme Theme { get; set; } = AppTheme.Dark;
}

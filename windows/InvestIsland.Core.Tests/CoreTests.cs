using InvestIsland.Core.Models;
using InvestIsland.Core.Services;
using Xunit;

namespace InvestIsland.Core.Tests;

public class CoreTests
{
    [Fact]
    public void MultiCurrencyPortfolioCalculation_ConvertsTryAndUsdAccurately()
    {
        var positions = new List<PortfolioPosition>
        {
            new() { Symbol = "THYAO.IS", DisplaySymbol = "THYAO", Name = "THY", Category = MarketCategory.Bist, Quantity = 100, AverageCost = 250, Currency = AssetCurrency.TRY },
            new() { Symbol = "AAPL", DisplaySymbol = "AAPL", Name = "Apple", Category = MarketCategory.Us, Quantity = 10, AverageCost = 200, Currency = AssetCurrency.USD }
        };
        var quotes = new Dictionary<string, MarketQuote>
        {
            ["THYAO.IS"] = new() { Symbol = "THYAO.IS", Price = 300, PreviousClose = 290, Currency = AssetCurrency.TRY },
            ["AAPL"] = new() { Symbol = "AAPL", Price = 220, PreviousClose = 210, Currency = AssetCurrency.USD }
        };
        var rates = new ExchangeRates(usdTry: 35.0, eurTry: 38.0);

        var summaryTry = PortfolioCalculator.Calculate(positions, quotes, AssetCurrency.TRY, rates);
        Assert.Equal(107_000.0, summaryTry.TotalValue, 2);
        Assert.Equal(95_000.0, summaryTry.TotalCost, 2);
        Assert.Equal(12_000.0, summaryTry.TotalPnL, 2);
        Assert.Equal(4_500.0, summaryTry.DailyPnL, 2);
        Assert.Equal(2, summaryTry.Allocations.Count);

        var summaryUsd = PortfolioCalculator.Calculate(positions, quotes, AssetCurrency.USD, rates);
        Assert.Equal(107_000.0 / 35.0, summaryUsd.TotalValue, 2);
    }

    [Fact]
    public void GramGoldCalculation_DerivesFromOunceAndUsdTry()
    {
        var gold = new MarketQuote { Symbol = "GC=F", Price = 2700, PreviousClose = 2650, Currency = AssetCurrency.USD, Sparkline = new() { 2650, 2675, 2700 } };
        var fx = new MarketQuote { Symbol = "USDTRY=X", Price = 36, PreviousClose = 35.8, Currency = AssetCurrency.TRY, Sparkline = new() { 35.8, 35.9, 36.0 } };

        var gram = MarketDataService.ComputeGramGoldQuote(gold, fx);
        Assert.Equal(PopularSymbols.GramGoldSymbol, gram.Symbol);
        Assert.Equal(AssetCurrency.TRY, gram.Currency);
        Assert.Equal((2700.0 * 36.0) / PopularSymbols.TroyOunceGrams, gram.Price, 2);
        Assert.Equal(3, gram.Sparkline.Count);
        Assert.True(gram.ChangePercent > 0);
    }

    [Fact]
    public void YahooChartJson_ParsesPricesAndFiltersNulls()
    {
        const string json = """
        {
          "chart": {
            "result": [{
              "meta": {
                "currency": "TRY",
                "symbol": "THYAO.IS",
                "regularMarketPrice": 315.5,
                "chartPreviousClose": 300.0,
                "regularMarketDayHigh": 318.0,
                "regularMarketDayLow": 299.5,
                "marketState": "REGULAR"
              },
              "indicators": {
                "quote": [{ "close": [301.0, null, 305.5, 310.0, 315.5] }]
              }
            }]
          }
        }
        """;

        var q = MarketDataService.ParseYahooChartJson(json, "THYAO.IS");
        Assert.Equal("THYAO.IS", q.Symbol);
        Assert.Equal(AssetCurrency.TRY, q.Currency);
        Assert.Equal(315.5, q.Price, 3);
        Assert.Equal(new List<double> { 301.0, 305.5, 310.0, 315.5 }, q.Sparkline);
    }

    [Fact]
    public void TopMoverSelector_SelectsBiggestGainerAndLoser()
    {
        var items = new List<WatchlistItem>
        {
            new() { Symbol = "A", DisplaySymbol = "A" },
            new() { Symbol = "B", DisplaySymbol = "B" },
            new() { Symbol = "C", DisplaySymbol = "C" }
        };
        var quotes = new Dictionary<string, MarketQuote>
        {
            ["A"] = new() { Symbol = "A", Price = 104, PreviousClose = 100 },
            ["B"] = new() { Symbol = "B", Price = 92, PreviousClose = 100 },
            ["C"] = new() { Symbol = "C", Price = 102, PreviousClose = 100 }
        };

        Assert.Equal("B", TopMoverSelector.SelectTopMover(items, quotes, TopMoverDirection.BiggestMove)?.Item.Symbol);
        Assert.Equal("A", TopMoverSelector.SelectTopMover(items, quotes, TopMoverDirection.TopGainer)?.Item.Symbol);
        Assert.Equal("B", TopMoverSelector.SelectTopMover(items, quotes, TopMoverDirection.TopLoser)?.Item.Symbol);
    }

    [Fact]
    public void RssParser_ExtractsHeadlinesAndFlagsImportant()
    {
        const string rss = """
        <?xml version="1.0" encoding="UTF-8"?>
        <rss version="2.0">
          <channel>
            <item>
              <title>TCMB faiz kararı sonrası BIST 100 rekor tazeledi</title>
              <link>https://www.bloomberght.com/haber-1</link>
              <pubDate>Sun, 29 Nov 2026 12:00:00 +0300</pubDate>
            </item>
            <item>
              <title>Hafta sonu hava durumu raporu</title>
              <link>https://www.bloomberght.com/haber-2</link>
              <pubDate>Sun, 29 Nov 2026 11:00:00 +0300</pubDate>
            </item>
          </channel>
        </rss>
        """;

        var items = MarketNewsService.ParseRssFeed(rss, "BloombergHT");
        Assert.Equal(2, items.Count);
        Assert.True(items[0].IsImportant);
        Assert.False(items[1].IsImportant);
    }

    [Fact]
    public void AlertEngine_TriggersAndRespectsCooldown()
    {
        var now = DateTime.UtcNow;
        var alerts = new List<PriceAlert>
        {
            new() { Symbol = "THYAO.IS", DisplaySymbol = "THYAO", Condition = AlertCondition.PriceAbove, Threshold = 310 },
            new() { Symbol = "BTC-USD", DisplaySymbol = "BTC", Condition = AlertCondition.PercentMoveDown, Threshold = 3 }
        };
        var quotes = new Dictionary<string, MarketQuote>
        {
            ["THYAO.IS"] = new() { Symbol = "THYAO.IS", Price = 315, PreviousClose = 300, Currency = AssetCurrency.TRY },
            ["BTC-USD"] = new() { Symbol = "BTC-USD", Price = 90_000, PreviousClose = 95_000, Currency = AssetCurrency.USD }
        };
        var tracked = new Dictionary<string, string> { ["THYAO.IS"] = "THYAO", ["BTC-USD"] = "BTC" };

        var first = AlertEngine.Evaluate(alerts, quotes, 4.0, tracked, new(), ResolvedLanguage.Turkish, 900, now);
        Assert.Equal(4, first.Triggered.Count);

        var second = AlertEngine.Evaluate(alerts, quotes, 4.0, tracked, first.NewAutoMoveKeys, ResolvedLanguage.Turkish, 900, now.AddMinutes(1));
        Assert.Empty(second.Triggered);
    }

    [Fact]
    public void ProviderSymbolMappers_TranslateCorrectly()
    {
        Assert.Equal("THYAO:BIST", MarketDataService.MapSymbolForTwelveData("THYAO.IS"));
        Assert.Equal("BTC/USD", MarketDataService.MapSymbolForTwelveData("BTC-USD"));
        Assert.Equal("USD/TRY", MarketDataService.MapSymbolForTwelveData("USDTRY=X"));
        Assert.Equal("BINANCE:BTCUSDT", MarketDataService.MapSymbolForFinnhub("BTC-USD"));
        Assert.Null(MarketDataService.MapSymbolForFinnhub("THYAO.IS"));
    }

    [Fact]
    public void StorageService_RoundTripsJson()
    {
        var dir = Path.Combine(Path.GetTempPath(), $"InvestIslandWinTest-{Guid.NewGuid():N}");
        try
        {
            var storage = new StorageService(dir);
            var settings = new AppSettings
            {
                CompactMode = CompactDisplayMode.Watchlist,
                ListTransitionStyle = ListTransitionStyle.Marquee,
                DockPosition = TaskbarDockPosition.TaskbarLeft,
                Language = AppLanguage.English
            };
            storage.SaveSettings(settings);
            var loaded = storage.LoadAll();
            Assert.Equal(CompactDisplayMode.Watchlist, loaded.Settings.CompactMode);
            Assert.Equal(ListTransitionStyle.Marquee, loaded.Settings.ListTransitionStyle);
            Assert.Equal(TaskbarDockPosition.TaskbarLeft, loaded.Settings.DockPosition);
            Assert.Equal(AppLanguage.English, loaded.Settings.Language);
            Assert.Empty(loaded.Portfolio);
        }
        finally
        {
            if (Directory.Exists(dir)) Directory.Delete(dir, true);
        }
    }

    [Fact]
    public void PersonalizedNewsFilter_BlocksGenericNoiseAndMatchesUserAssets()
    {
        var tokens = MarketNewsService.BuildPersonalizedTokens(
            new[] { "THYAO.IS", "NVDA" },
            new[] { "Türk Hava Yolları", "NVIDIA Corp." },
            "temettü");
        var now = DateTime.UtcNow;

        var noise = new MarketNewsItem
        {
            Id = "n1",
            Title = "Borsa haftaya yatay başladı, dolar sakin seyrediyor",
            PublishedAt = now,
            IsImportant = MarketNewsService.IsHighImpactHeadline("Borsa haftaya yatay başladı, dolar sakin seyrediyor")
        };
        noise.IsPersonalizedMatch = MarketNewsService.MatchesPersonalizedTokens(noise, tokens);
        Assert.False(noise.IsImportant);
        Assert.False(MarketNewsService.ShouldNotify(noise, NewsScope.MyAssetsAndMacro, now));

        var thyEarnings = new MarketNewsItem
        {
            Id = "n2",
            Title = "Türk Hava Yolları beklenti üzeri bilanço açıkladı",
            PublishedAt = now,
            IsImportant = MarketNewsService.IsHighImpactHeadline("Türk Hava Yolları beklenti üzeri bilanço açıkladı")
        };
        thyEarnings.IsPersonalizedMatch = MarketNewsService.MatchesPersonalizedTokens(thyEarnings, tokens);
        Assert.True(thyEarnings.IsPersonalizedMatch);
        Assert.True(MarketNewsService.ShouldNotify(thyEarnings, NewsScope.MyAssets, now));

        var staleMacro = new MarketNewsItem
        {
            Id = "n3",
            Title = "TCMB faiz kararı açıklandı",
            PublishedAt = now.AddHours(-2),
            IsImportant = true
        };
        Assert.False(MarketNewsService.ShouldNotify(staleMacro, NewsScope.MyAssetsAndMacro, now));
    }
}

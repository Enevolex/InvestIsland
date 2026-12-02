import BorsaIslandCore
import Foundation

var passed = 0
var failed = 0

@MainActor func expect(_ condition: Bool, _ message: String, file: StaticString = #file, line: UInt = #line) {
    if condition {
        passed += 1
    } else {
        failed += 1
        fputs("❌ FAIL [\(file):\(line)]: \(message)\n", stderr)
    }
}

@MainActor func runTest(_ name: String, _ block: @MainActor () throws -> Void) {
    let beforeFail = failed
    do {
        try block()
        if failed == beforeFail {
            print("✅ \(name)")
        }
    } catch {
        failed += 1
        fputs("❌ ERROR in \(name): \(error)\n", stderr)
    }
}

runTest("Multi-currency portfolio calculation (TRY + USD)") {
    let positions = [
        PortfolioPosition(
            symbol: "THYAO.IS",
            displaySymbol: "THYAO",
            name: "Türk Hava Yolları",
            category: .bist,
            quantity: 100,
            averageCost: 250.0,
            currency: .try
        ),
        PortfolioPosition(
            symbol: "AAPL",
            displaySymbol: "AAPL",
            name: "Apple",
            category: .us,
            quantity: 10,
            averageCost: 200.0,
            currency: .usd
        )
    ]
    let quotes: [String: MarketQuote] = [
        "THYAO.IS": MarketQuote(symbol: "THYAO.IS", price: 300.0, previousClose: 290.0, currency: .try),
        "AAPL": MarketQuote(symbol: "AAPL", price: 220.0, previousClose: 210.0, currency: .usd)
    ]
    let rates = ExchangeRates(usdTry: 35.0, eurTry: 38.0)

    let summaryTry = PortfolioCalculator.calculate(positions: positions, quotes: quotes, baseCurrency: .try, rates: rates)
    expect(abs(summaryTry.totalValue - 107_000.0) < 0.01, "Expected 107,000 TRY total, got \(summaryTry.totalValue)")
    expect(abs(summaryTry.totalCost - 95_000.0) < 0.01, "Expected 95,000 TRY cost, got \(summaryTry.totalCost)")
    expect(abs(summaryTry.totalPnL - 12_000.0) < 0.01, "Expected +12,000 TRY total PnL, got \(summaryTry.totalPnL)")
    expect(abs(summaryTry.dailyPnL - 4_500.0) < 0.01, "Expected +4,500 TRY daily PnL, got \(summaryTry.dailyPnL)")
    expect(summaryTry.allocations.count == 2, "Expected 2 category allocations")

    let summaryUsd = PortfolioCalculator.calculate(positions: positions, quotes: quotes, baseCurrency: .usd, rates: rates)
    expect(abs(summaryUsd.totalValue - (107_000.0 / 35.0)) < 0.01, "USD base conversion mismatch")
}

runTest("Gram Gold synthetic calculation from GC=F and USDTRY=X") {
    let goldOunce = MarketQuote(
        symbol: "GC=F",
        price: 2700.0,
        previousClose: 2650.0,
        dayHigh: 2710.0,
        dayLow: 2640.0,
        currency: .usd,
        sparkline: [2650, 2675, 2700]
    )
    let usdTry = MarketQuote(
        symbol: "USDTRY=X",
        price: 36.0,
        previousClose: 35.8,
        dayHigh: 36.1,
        dayLow: 35.7,
        currency: .try,
        sparkline: [35.8, 35.9, 36.0]
    )

    let gram = YahooFinanceService.computeGramGoldQuote(goldOunce: goldOunce, usdTry: usdTry)
    let expectedPrice = (2700.0 * 36.0) / PopularSymbols.troyOunceGrams
    let expectedPrev = (2650.0 * 35.8) / PopularSymbols.troyOunceGrams

    expect(gram.symbol == PopularSymbols.gramGoldSymbol, "Symbol should be GRAM-ALTIN")
    expect(gram.currency == .try, "Currency should be TRY")
    expect(abs(gram.price - expectedPrice) < 0.01, "Gram gold price mismatch")
    expect(abs(gram.previousClose - expectedPrev) < 0.01, "Gram gold prevClose mismatch")
    expect(gram.sparkline.count == 3, "Sparkline length mismatch")
    expect(gram.changePercent > 0, "Gram gold changePercent should be positive")
}

runTest("Yahoo Finance v8 chart response parsing & null close filtering") {
    let json = """
    {
      "chart": {
        "result": [
          {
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
              "quote": [
                {
                  "close": [301.0, null, 305.5, 310.0, 315.5]
                }
              ]
            }
          }
        ]
      }
    }
    """

    let quote = try YahooFinanceService.parseChartResponse(data: Data(json.utf8), requestedSymbol: "THYAO.IS")
    expect(quote.symbol == "THYAO.IS", "Symbol mismatch")
    expect(quote.currency == .try, "Currency should be TRY")
    expect(abs(quote.price - 315.5) < 0.001, "Price mismatch")
    expect(abs(quote.previousClose - 300.0) < 0.001, "Prev close mismatch")
    expect(quote.sparkline == [301.0, 305.5, 310.0, 315.5], "Null closes not filtered cleanly")
}

runTest("AlertEngine triggers price & sharp-move alerts with cooldown") {
    let now = Date()
    let alerts = [
        PriceAlert(symbol: "THYAO.IS", displaySymbol: "THYAO", condition: .priceAbove, threshold: 310.0),
        PriceAlert(symbol: "BTC-USD", displaySymbol: "BTC", condition: .percentMoveDown, threshold: 3.0)
    ]
    let quotes: [String: MarketQuote] = [
        "THYAO.IS": MarketQuote(symbol: "THYAO.IS", price: 315.0, previousClose: 300.0, currency: .try),
        "BTC-USD": MarketQuote(symbol: "BTC-USD", price: 90_000.0, previousClose: 95_000.0, currency: .usd)
    ]

    let first = AlertEngine.evaluate(
        alerts: alerts,
        quotes: quotes,
        autoMoveThresholdPercent: 4.0,
        trackedSymbols: ["THYAO.IS": "THYAO", "BTC-USD": "BTC"],
        alreadyNotifiedAutoMoves: [],
        cooldownSeconds: 900,
        now: now
    )
    expect(first.result.triggered.count == 4, "Expected 4 alerts, got \(first.result.triggered.count)")

    let second = AlertEngine.evaluate(
        alerts: first.result.updatedAlerts,
        quotes: quotes,
        autoMoveThresholdPercent: 4.0,
        trackedSymbols: ["THYAO.IS": "THYAO", "BTC-USD": "BTC"],
        alreadyNotifiedAutoMoves: first.newAutoMoveKeys,
        cooldownSeconds: 900,
        now: now.addingTimeInterval(60)
    )
    expect(second.result.triggered.isEmpty, "Cooldown should prevent immediate re-triggering")
}

runTest("StorageService JSON round-trip persistence") {
    let tempDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("BorsaIslandSelfTest-\(UUID().uuidString)", isDirectory: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let storage = StorageService(baseDirectory: tempDir)
    let customWatchlist = [
        WatchlistItem(symbol: "NVDA", displaySymbol: "NVDA", name: "NVIDIA", category: .us, currency: .usd)
    ]
    var customSettings = AppSettings()
    customSettings.compactMode = .watchlist
    customSettings.listTransitionStyle = .marquee
    customSettings.newsNotificationsEnabled = false
    customSettings.privacyMode = true

    storage.saveWatchlist(customWatchlist)
    storage.saveSettings(customSettings)

    let loaded = storage.loadAll()
    expect(loaded.watchlist == customWatchlist, "Watchlist round-trip mismatch")
    expect(loaded.settings.compactMode == .watchlist, "CompactMode round-trip mismatch")
    expect(loaded.settings.listTransitionStyle == .marquee, "ListTransitionStyle round-trip mismatch")
    expect(loaded.settings.newsNotificationsEnabled == false, "News toggle round-trip mismatch")
    expect(loaded.settings.privacyMode == true, "PrivacyMode round-trip mismatch")
}

runTest("TopMoverSelector picks biggestMove, topGainer and topLoser accurately") {
    let items = [
        WatchlistItem(symbol: "A", displaySymbol: "A", name: "Asset A", category: .bist, currency: .try),
        WatchlistItem(symbol: "B", displaySymbol: "B", name: "Asset B", category: .us, currency: .usd),
        WatchlistItem(symbol: "C", displaySymbol: "C", name: "Asset C", category: .crypto, currency: .usd)
    ]
    let quotes: [String: MarketQuote] = [
        "A": MarketQuote(symbol: "A", price: 104, previousClose: 100, currency: .try),  // +4%
        "B": MarketQuote(symbol: "B", price: 92, previousClose: 100, currency: .usd),   // -8%
        "C": MarketQuote(symbol: "C", price: 102, previousClose: 100, currency: .usd)   // +2%
    ]

    let biggest = TopMoverSelector.selectTopMover(from: items, quotes: quotes, direction: .biggestMove)
    let gainer = TopMoverSelector.selectTopMover(from: items, quotes: quotes, direction: .topGainer)
    let loser = TopMoverSelector.selectTopMover(from: items, quotes: quotes, direction: .topLoser)

    expect(biggest?.item.symbol == "B", "Biggest absolute move should be B (-8%)")
    expect(gainer?.item.symbol == "A", "Top gainer should be A (+4%)")
    expect(loser?.item.symbol == "B", "Top loser should be B (-8%)")
}

runTest("MarketNewsService parses Yahoo news JSON and flags high-impact news") {
    let json = """
    {
      "news": [
        {
          "uuid": "n-1",
          "title": "Fed announces unexpected rate cut boosting markets",
          "publisher": "Reuters",
          "link": "https://example.com/news/1",
          "providerPublishTime": 1732800000,
          "relatedTickers": ["^GSPC"]
        },
        {
          "uuid": "n-2",
          "title": "Local office opens a new branch",
          "publisher": "Daily",
          "link": "https://example.com/news/2",
          "providerPublishTime": 1732800100
        }
      ]
    }
    """

    let parsed = try MarketNewsService.parseYahooNewsResponse(data: Data(json.utf8))
    expect(parsed.count == 2, "Expected 2 news items")
    expect(parsed[0].isImportant == true, "Fed rate cut should be flagged important")
    expect(parsed[1].isImportant == false, "Routine item should not be flagged important")
}

runTest("AppSettings decodes legacy settings JSON without breaking") {
    let legacyJSON = """
    {
      "compactMode": "rotatingTicker",
      "displayStyle": "auto",
      "baseCurrency": "TRY"
    }
    """
    let decoded = try JSONDecoder().decode(AppSettings.self, from: Data(legacyJSON.utf8))
    expect(decoded.compactMode == .watchlist, "Legacy rotatingTicker should migrate to .watchlist")
    expect(decoded.listTransitionStyle == .fade, "Missing listTransitionStyle should default to .fade")
    expect(decoded.newsNotificationsEnabled == true, "Missing news toggle should default to true")
    expect(decoded.hasCompletedOnboarding == false, "Missing onboarding flag should default to false")
    expect(decoded.enabledNewsSources == NewsSource.defaultSources, "Missing news sources should default cleanly")
    expect(decoded.dataProvider == .yahooFree, "Missing data provider should default to yahooFree")
}

runTest("RSS XML parser extracts news items and detects high-impact Turkish & English headlines") {
    let rss = """
    <?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0">
      <channel>
        <title>BloombergHT</title>
        <item>
          <title>TCMB faiz kararı sonrası BIST 100 rekor tazeledi</title>
          <link>https://www.bloomberght.com/haber-1</link>
          <pubDate>Sun, 29 Nov 2026 12:00:00 +0300</pubDate>
          <guid>bht-1</guid>
        </item>
        <item>
          <title>Hafta sonu hava durumu raporu</title>
          <link>https://www.bloomberght.com/haber-2</link>
          <pubDate>Sun, 29 Nov 2026 11:00:00 +0300</pubDate>
          <guid>bht-2</guid>
        </item>
      </channel>
    </rss>
    """
    let items = MarketNewsService.parseRSSFeed(data: Data(rss.utf8), publisherName: "BloombergHT")
    expect(items.count == 2, "Expected 2 RSS items")
    expect(items[0].publisher == "BloombergHT", "Publisher mismatch")
    expect(items[0].isImportant == true, "TCMB/BIST headline should be marked important")
    expect(items[1].isImportant == false, "Weather headline should not be marked important")
}

runTest("Real-time API symbol mappers translate BIST, Crypto and FX cleanly") {
    expect(YahooFinanceService.mapSymbolForTwelveData("THYAO.IS") == "THYAO:BIST", "TwelveData BIST map mismatch")
    expect(YahooFinanceService.mapSymbolForTwelveData("BTC-USD") == "BTC/USD", "TwelveData Crypto map mismatch")
    expect(YahooFinanceService.mapSymbolForTwelveData("USDTRY=X") == "USD/TRY", "TwelveData FX map mismatch")
    expect(YahooFinanceService.mapSymbolForFinnhub("BTC-USD") == "BINANCE:BTCUSDT", "Finnhub Crypto map mismatch")
    expect(YahooFinanceService.mapSymbolForFinnhub("THYAO.IS") == nil, "Finnhub should gracefully fall back for BIST")
}

runTest("MarketSimulationEngine generates realistic quotes including GRAM-ALTIN") {
    let syms = PopularSymbols.starterWatchlist.map(\.symbol)
    let tick1 = MarketSimulationEngine.nextTick(symbols: syms, previousQuotes: [:])
    expect(tick1.count >= syms.count, "All starter symbols should have simulated quotes")
    expect((tick1[PopularSymbols.gramGoldSymbol]?.price ?? 0) > 1000, "Simulated Gram Gold should be realistic")
    let tick2 = MarketSimulationEngine.nextTick(symbols: syms, previousQuotes: tick1)
    expect(tick2[PopularSymbols.gramGoldSymbol]?.sparkline.isEmpty == false, "Tick 2 should maintain sparkline")
}

runTest("Smart personalized news filter blocks generic noise and passes relevant catalysts") {
    let tokens = MarketNewsService.buildPersonalizedTokens(
        symbols: ["THYAO.IS", "NVDA"],
        assetNames: ["Türk Hava Yolları", "NVIDIA Corp."],
        customKeywords: "temettü"
    )
    let now = Date()
    let genericNoise = MarketNewsItem(
        id: "n1",
        title: "Borsa haftaya yatay başladı, dolar sakin seyrediyor",
        publisher: "BloombergHT",
        link: "https://example.com/1",
        publishedAt: now,
        isImportant: MarketNewsService.isHighImpactHeadline("Borsa haftaya yatay başladı, dolar sakin seyrediyor"),
        isPersonalizedMatch: false
    )
    expect(genericNoise.isImportant == false, "Generic daily market summary must NOT be flagged high-impact")
    expect(MarketNewsService.shouldNotify(item: genericNoise, scope: .myAssetsAndMacro, now: now) == false, "Generic noise must NOT trigger popup notification")

    var thyEarnings = MarketNewsItem(
        id: "n2",
        title: "Türk Hava Yolları beklenti üzeri bilanço açıkladı",
        publisher: "BloombergHT",
        link: "https://example.com/2",
        publishedAt: now,
        isImportant: MarketNewsService.isHighImpactHeadline("Türk Hava Yolları beklenti üzeri bilanço açıkladı")
    )
    thyEarnings.isPersonalizedMatch = MarketNewsService.matchesPersonalizedTokens(item: thyEarnings, tokens: tokens)
    expect(thyEarnings.isPersonalizedMatch == true, "Company name alias should match user's THYAO.IS holding")
    expect(MarketNewsService.shouldNotify(item: thyEarnings, scope: .myAssets, now: now) == true, "User asset earnings should trigger notification")

    let staleNews = MarketNewsItem(
        id: "n3",
        title: "TCMB faiz kararı açıklandı",
        publisher: "BloombergHT",
        link: "https://example.com/3",
        publishedAt: now.addingTimeInterval(-3600 * 2),
        isImportant: true,
        isPersonalizedMatch: false
    )
    expect(MarketNewsService.shouldNotify(item: staleNews, scope: .myAssetsAndMacro, now: now) == false, "Stale news (>45m old) must NOT trigger popup")
}

print("\nSummary: \(passed) assertions passed, \(failed) failed.")
if failed > 0 {
    exit(1)
}

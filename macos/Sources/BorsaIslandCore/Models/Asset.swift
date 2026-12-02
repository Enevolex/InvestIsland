import Foundation

public enum MarketCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case bist
    case us
    case crypto
    case forexCommodity

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }
    public var shortTitle: String { shortTitle(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .bist: return "BIST"
        case .us: return lang.text("ABD", "US")
        case .crypto: return lang.text("Kripto", "Crypto")
        case .forexCommodity: return lang.text("Döviz & Emtia", "FX & Commodities")
        }
    }

    public func shortTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .bist: return "BIST"
        case .us: return lang.text("ABD", "US")
        case .crypto: return lang.text("Kripto", "Crypto")
        case .forexCommodity: return lang.text("Döviz", "FX")
        }
    }

    public var systemImage: String {
        switch self {
        case .bist: return "building.columns"
        case .us: return "chart.line.uptrend.xyaxis"
        case .crypto: return "bitcoinsign.circle"
        case .forexCommodity: return "banknote"
        }
    }
}

public enum AssetCurrency: String, Codable, CaseIterable, Identifiable, Sendable {
    case `try` = "TRY"
    case usd = "USD"
    case eur = "EUR"

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .try: return "₺"
        case .usd: return "$"
        case .eur: return "€"
        }
    }

    public var code: String { rawValue }

    public static func from(code: String?) -> AssetCurrency {
        guard let upper = code?.uppercased() else { return .usd }
        switch upper {
        case "TRY", "TL": return .try
        case "EUR": return .eur
        default: return .usd
        }
    }
}

public struct WatchlistItem: Identifiable, Codable, Hashable, Sendable {
    public var id: String { symbol }
    public var symbol: String
    public var displaySymbol: String
    public var name: String
    public var category: MarketCategory
    public var currency: AssetCurrency

    public init(
        symbol: String,
        displaySymbol: String,
        name: String,
        category: MarketCategory,
        currency: AssetCurrency
    ) {
        self.symbol = symbol
        self.displaySymbol = displaySymbol
        self.name = name
        self.category = category
        self.currency = currency
    }
}

public struct MarketQuote: Codable, Hashable, Sendable {
    public var symbol: String
    public var price: Double
    public var previousClose: Double
    public var change: Double
    public var changePercent: Double
    public var dayHigh: Double?
    public var dayLow: Double?
    public var currency: AssetCurrency
    public var marketState: String
    public var sparkline: [Double]
    public var isDelayed: Bool
    public var providerName: String
    public var updatedAt: Date

    public init(
        symbol: String,
        price: Double,
        previousClose: Double,
        change: Double? = nil,
        changePercent: Double? = nil,
        dayHigh: Double? = nil,
        dayLow: Double? = nil,
        currency: AssetCurrency = .usd,
        marketState: String = "REGULAR",
        sparkline: [Double] = [],
        isDelayed: Bool = true,
        providerName: String = "Yahoo Finance",
        updatedAt: Date = Date()
    ) {
        self.symbol = symbol
        self.price = price
        self.previousClose = previousClose
        let computedChange = change ?? (price - previousClose)
        self.change = computedChange
        if let pct = changePercent {
            self.changePercent = pct
        } else if previousClose > 0 {
            self.changePercent = (computedChange / previousClose) * 100.0
        } else {
            self.changePercent = 0
        }
        self.dayHigh = dayHigh
        self.dayLow = dayLow
        self.currency = currency
        self.marketState = marketState
        self.sparkline = sparkline
        self.isDelayed = isDelayed
        self.providerName = providerName
        self.updatedAt = updatedAt
    }

    public var isPositive: Bool { changePercent >= 0 }

    public var isMarketOpen: Bool {
        let upper = marketState.uppercased()
        return upper == "REGULAR" || upper == "PRE" || upper == "POST"
    }
}

public enum ChartRange: String, CaseIterable, Identifiable, Sendable {
    case day = "1d"
    case week = "5d"
    case month = "1mo"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .day: return "1G"
        case .week: return "1H"
        case .month: return "1A"
        }
    }

    public var yahooInterval: String {
        switch self {
        case .day: return "5m"
        case .week: return "30m"
        case .month: return "1d"
        }
    }
}

public struct PortfolioPosition: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var symbol: String
    public var displaySymbol: String
    public var name: String
    public var category: MarketCategory
    public var quantity: Double
    public var averageCost: Double
    public var currency: AssetCurrency
    public var notes: String

    public init(
        id: UUID = UUID(),
        symbol: String,
        displaySymbol: String,
        name: String,
        category: MarketCategory,
        quantity: Double,
        averageCost: Double,
        currency: AssetCurrency,
        notes: String = ""
    ) {
        self.id = id
        self.symbol = symbol
        self.displaySymbol = displaySymbol
        self.name = name
        self.category = category
        self.quantity = quantity
        self.averageCost = averageCost
        self.currency = currency
        self.notes = notes
    }
}

public enum AlertCondition: String, Codable, CaseIterable, Identifiable, Sendable {
    case priceAbove
    case priceBelow
    case percentMoveUp
    case percentMoveDown
    case percentMoveEither

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .priceAbove: return lang.text("Fiyat Üstüne Çıkarsa (≥)", "Price Above (≥)")
        case .priceBelow: return lang.text("Fiyat Altına Düşerse (≤)", "Price Below (≤)")
        case .percentMoveUp: return lang.text("Günlük Yükseliş (+%)", "Daily Gain (+%)")
        case .percentMoveDown: return lang.text("Günlük Düşüş (-%)", "Daily Drop (-%)")
        case .percentMoveEither: return lang.text("Sert Hareket (±%)", "Sharp Move (±%)")
        }
    }

    public var shortBadge: String {
        switch self {
        case .priceAbove: return "≥"
        case .priceBelow: return "≤"
        case .percentMoveUp: return "+%"
        case .percentMoveDown: return "-%"
        case .percentMoveEither: return "±%"
        }
    }

    public var isPercentage: Bool {
        switch self {
        case .priceAbove, .priceBelow: return false
        case .percentMoveUp, .percentMoveDown, .percentMoveEither: return true
        }
    }
}

public struct PriceAlert: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var symbol: String
    public var displaySymbol: String
    public var condition: AlertCondition
    public var threshold: Double
    public var isEnabled: Bool
    public var lastTriggeredAt: Date?
    public var note: String

    public init(
        id: UUID = UUID(),
        symbol: String,
        displaySymbol: String,
        condition: AlertCondition,
        threshold: Double,
        isEnabled: Bool = true,
        lastTriggeredAt: Date? = nil,
        note: String = ""
    ) {
        self.id = id
        self.symbol = symbol
        self.displaySymbol = displaySymbol
        self.condition = condition
        self.threshold = threshold
        self.isEnabled = isEnabled
        self.lastTriggeredAt = lastTriggeredAt
        self.note = note
    }
}

public struct TriggeredAlert: Identifiable, Hashable, Sendable {
    public var id: UUID
    public var alertId: UUID?
    public var symbol: String
    public var displaySymbol: String
    public var title: String
    public var message: String
    public var isPositive: Bool
    public var price: Double
    public var changePercent: Double
    public var currency: AssetCurrency
    public var triggeredAt: Date

    public init(
        id: UUID = UUID(),
        alertId: UUID? = nil,
        symbol: String,
        displaySymbol: String,
        title: String,
        message: String,
        isPositive: Bool,
        price: Double,
        changePercent: Double,
        currency: AssetCurrency,
        triggeredAt: Date = Date()
    ) {
        self.id = id
        self.alertId = alertId
        self.symbol = symbol
        self.displaySymbol = displaySymbol
        self.title = title
        self.message = message
        self.isPositive = isPositive
        self.price = price
        self.changePercent = changePercent
        self.currency = currency
        self.triggeredAt = triggeredAt
    }
}

// MARK: - Market News Model

public struct MarketNewsItem: Identifiable, Codable, Hashable, Sendable {
    public var id: String
    public var title: String
    public var publisher: String
    public var link: String
    public var publishedAt: Date
    public var relatedSymbol: String?
    public var isImportant: Bool
    public var isPersonalizedMatch: Bool

    public init(
        id: String,
        title: String,
        publisher: String,
        link: String,
        publishedAt: Date = Date(),
        relatedSymbol: String? = nil,
        isImportant: Bool = true,
        isPersonalizedMatch: Bool = false
    ) {
        self.id = id
        self.title = title
        self.publisher = publisher
        self.link = link
        self.publishedAt = publishedAt
        self.relatedSymbol = relatedSymbol
        self.isImportant = isImportant
        self.isPersonalizedMatch = isPersonalizedMatch
    }
}

public enum NewsScope: String, Codable, CaseIterable, Identifiable, Sendable {
    case myAssets
    case myAssetsAndMacro
    case allMarkets

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .myAssets: return lang.text("Sadece Portföy & Takip Listem", "My Portfolio & Watchlist Only")
        case .myAssetsAndMacro: return lang.text("Varlıklarım + Kritik Makro (Önerilen)", "My Assets + Major Macro (Recommended)")
        case .allMarkets: return lang.text("Tüm Piyasalar (Sadece Çok Kritik)", "All Markets (Critical Only)")
        }
    }
}

public enum NewsSource: String, Codable, CaseIterable, Identifiable, Sendable {
    case bloombergHT
    case investingTR
    case yahooFinance
    case cnbc
    case coindesk

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .bloombergHT: return "BloombergHT"
        case .investingTR: return "Investing.com TR"
        case .yahooFinance: return "Yahoo Finance"
        case .cnbc: return "CNBC Finance"
        case .coindesk: return "CoinDesk"
        }
    }

    public var subtitle: String { subtitle(in: .turkish) }

    public func subtitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .bloombergHT: return lang.text("Türkçe BIST, TCMB, döviz & ekonomi son dakika", "Turkish BIST, central bank, FX & economy news")
        case .investingTR: return lang.text("Türkçe borsa, hisse, altın & küresel piyasalar", "Turkish markets, equities, gold & global news")
        case .yahooFinance: return lang.text("Takip ettiğin sembollere özel küresel haberler", "Symbol-specific global market headlines")
        case .cnbc: return lang.text("ABD borsaları, Fed ve Wall Street akışı", "US stocks, Fed & Wall Street feed")
        case .coindesk: return lang.text("Bitcoin, Ethereum ve kripto para haberleri", "Bitcoin, Ethereum & crypto market news")
        }
    }

    public var rssURL: String? {
        switch self {
        case .bloombergHT: return "https://www.bloomberght.com/rss"
        case .investingTR: return "https://tr.investing.com/rss/news.rss"
        case .cnbc: return "https://search.cnbc.com/rs/search/combinedcms/view.xml?partnerId=wrss01&id=10000664"
        case .coindesk: return "https://www.coindesk.com/arc/outboundfeeds/rss/"
        case .yahooFinance: return nil
        }
    }

    public static let defaultSources: [NewsSource] = [.bloombergHT, .investingTR, .yahooFinance]
}

public enum MarketDataProvider: String, Codable, CaseIterable, Identifiable, Sendable {
    case yahooFree
    case twelveData
    case finnhub
    case alphaVantage

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }
    public var shortBadge: String { shortBadge(in: .turkish) }
    public var helpDescription: String { helpDescription(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .yahooFree: return lang.text("Yahoo Finance (Ücretsiz · ~15 dk Gecikmeli)", "Yahoo Finance (Free · ~15m Delayed)")
        case .twelveData: return lang.text("Twelve Data (API Key · Gerçek Zamanlı)", "Twelve Data (API Key · Real-Time)")
        case .finnhub: return lang.text("Finnhub (API Key · Gerçek Zamanlı)", "Finnhub (API Key · Real-Time)")
        case .alphaVantage: return lang.text("Alpha Vantage (API Key · Canlı)", "Alpha Vantage (API Key · Live)")
        }
    }

    public func shortBadge(in lang: ResolvedLanguage) -> String {
        switch self {
        case .yahooFree: return lang.text("Gecikmeli (~15dk)", "Delayed (~15m)")
        case .twelveData: return lang.text("Twelve Data · Canlı", "Twelve Data · Live")
        case .finnhub: return lang.text("Finnhub · Canlı", "Finnhub · Live")
        case .alphaVantage: return lang.text("Alpha Vantage · Canlı", "Alpha Vantage · Live")
        }
    }

    public var requiresAPIKey: Bool {
        self != .yahooFree
    }

    public func helpDescription(in lang: ResolvedLanguage) -> String {
        switch self {
        case .yahooFree:
            return lang.text(
                "API anahtarı gerektirmez. BIST, ABD, Kripto ve Altın/Döviz destekler ancak bazı borsalarda 15 dk gecikmeli olabilir.",
                "No API key required. Supports BIST, US, Crypto, Gold & FX, but quotes on some exchanges may be delayed by ~15 minutes."
            )
        case .twelveData:
            return lang.text(
                "twelvedata.com üzerinden alacağın API key ile BIST, ABD, Döviz ve Kripto için gecikmesiz canlı veri sağlar (desteklenmeyen sembollerde otomatik Yahoo yedeği).",
                "Provides real-time BIST, US, FX & Crypto quotes using your twelvedata.com API key (automatic Yahoo fallback for unsupported symbols)."
            )
        case .finnhub:
            return lang.text(
                "finnhub.io üzerinden alacağın API key ile ABD hisseleri ve Kripto için anlık canlı fiyat sağlar (BIST için otomatik Yahoo yedeği).",
                "Provides real-time US equities & Crypto quotes using your finnhub.io API key (automatic Yahoo fallback for BIST)."
            )
        case .alphaVantage:
            return lang.text(
                "alphavantage.co üzerinden alacağın API key ile küresel hisse fiyatlarını çeker (desteklenmeyenlerde otomatik Yahoo yedeği).",
                "Fetches global stock quotes using your alphavantage.co API key (automatic Yahoo fallback for unsupported symbols)."
            )
        }
    }

    public var apiSignupURL: String {
        switch self {
        case .yahooFree: return "https://finance.yahoo.com"
        case .twelveData: return "https://twelvedata.com/pricing"
        case .finnhub: return "https://finnhub.io/register"
        case .alphaVantage: return "https://www.alphavantage.co/support/#api-key"
        }
    }
}

// MARK: - Dynamic Island Modes & Styles

public enum CompactDisplayMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case portfolioSummary
    case watchlist
    case popularMarkets
    case pinnedAsset
    case minimal

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }
    public var subtitle: String { subtitle(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .portfolioSummary: return lang.text("Portföy Takip Modu", "Portfolio Mode")
        case .watchlist: return lang.text("Takip Listesi Modu", "Watchlist Mode")
        case .popularMarkets: return lang.text("Genel Popüler Hisseler", "Popular Markets")
        case .pinnedAsset: return lang.text("Sabitlenen Tek Varlık", "Pinned Asset")
        case .minimal: return lang.text("Minimal (Hover'da Aç)", "Minimal (Hover to Open)")
        }
    }

    public func subtitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .portfolioSummary: return lang.text("Toplam portföy değerin ve günlük kâr/zarar yüzdesi", "Your total portfolio value and daily P&L percentage")
        case .watchlist: return lang.text("Takip listendeki hisseleri seçtiğin animasyonla gösterir", "Displays your watchlist with your chosen transition")
        case .popularMarkets: return lang.text("BIST, ABD, Kripto ve Altın/Döviz popüler varlıkları", "Trending stocks, crypto, gold & FX across global markets")
        case .pinnedAsset: return lang.text("Ada'ya sabitlediğin tek bir hisse/kripto/kur", "A single favorite stock, crypto or currency pinned to the island")
        case .minimal: return lang.text("Sade kapalı görünüm, imleç gelince genişler", "Subtle collapsed look that expands on hover")
        }
    }

    public var systemImage: String {
        switch self {
        case .portfolioSummary: return "briefcase.fill"
        case .watchlist: return "list.bullet.rectangle.portrait.fill"
        case .popularMarkets: return "flame.fill"
        case .pinnedAsset: return "pin.fill"
        case .minimal: return "minus.rectangle"
        }
    }

    public var usesListFlow: Bool {
        self == .watchlist || self == .popularMarkets
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        if raw == "rotatingTicker" {
            self = .watchlist
        } else if let mode = CompactDisplayMode(rawValue: raw) {
            self = mode
        } else {
            self = .portfolioSummary
        }
    }
}

public enum ListTransitionStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case fade
    case marquee
    case topMover

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }
    public var shortTitle: String { shortTitle(in: .turkish) }
    public var subtitle: String { subtitle(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .fade: return lang.text("Teker Teker (Fade Geçiş)", "One-by-One (Fade)")
        case .marquee: return lang.text("Kayan Ekran (Marquee)", "Scrolling Ticker (Marquee)")
        case .topMover: return lang.text("Sadece En Yüksek Değişim", "Top Mover Only")
        }
    }

    public func shortTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .fade: return "Fade"
        case .marquee: return lang.text("Kayan Bant", "Marquee")
        case .topMover: return lang.text("En Çok Hareket", "Top Mover")
        }
    }

    public func subtitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .fade: return lang.text("Listedeki tüm varlıklar sırayla yumuşak solma efektiyle döner", "Cycles through every asset with a smooth cross-fade")
        case .marquee: return lang.text("Borsa ekranı gibi yatayda kesintisiz kayan şerit", "Continuous horizontal stock ticker across both sides of the notch")
        case .topMover: return lang.text("Listedeki en yüksek yüzde değişime sahip varlık öne çıkar", "Highlights the single asset with the largest percentage move")
        }
    }

    public var systemImage: String {
        switch self {
        case .fade: return "sparkles"
        case .marquee: return "arrow.left.and.right.text.vertical"
        case .topMover: return "bolt.fill"
        }
    }
}

public enum TopMoverDirection: String, Codable, CaseIterable, Identifiable, Sendable {
    case biggestMove
    case topGainer
    case topLoser

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .biggestMove: return lang.text("En Sert Hareket (±%)", "Biggest Move (±%)")
        case .topGainer: return lang.text("En Çok Yükselen (+%)", "Top Gainer (+%)")
        case .topLoser: return lang.text("En Çok Düşen (-%)", "Top Loser (-%)")
        }
    }
}

public enum IslandDisplayStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case auto
    case notch
    case floatingPill

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .auto: return lang.text("Otomatik (Çentik Algıla)", "Automatic (Detect Notch)")
        case .notch: return lang.text("Çentik Modu (Notch)", "Notch Mode")
        case .floatingPill: return lang.text("Yüzen Hap (Floating Pill)", "Floating Pill")
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var compactMode: CompactDisplayMode
    public var listTransitionStyle: ListTransitionStyle
    public var topMoverDirection: TopMoverDirection
    public var marqueeSpeed: Double
    public var compactWidthOffset: Double
    public var displayStyle: IslandDisplayStyle
    public var baseCurrency: AssetCurrency
    public var refreshIntervalSeconds: Int
    public var tickerRotationSeconds: Int
    public var hoverToExpand: Bool
    public var hoverDelayMs: Int
    public var privacyMode: Bool
    public var alertSoundEnabled: Bool
    public var autoMoveAlertPercent: Double
    public var newsNotificationsEnabled: Bool
    public var newsScope: NewsScope
    public var newsFilterKeywords: String
    public var enabledNewsSources: [NewsSource]
    public var dataProvider: MarketDataProvider
    public var apiKey: String
    public var simulationMode: Bool
    public var preferredScreenName: String?
    public var isIslandVisible: Bool
    public var pinnedSymbol: String?
    public var hasCompletedOnboarding: Bool
    public var language: AppLanguage

    public init(
        compactMode: CompactDisplayMode = .portfolioSummary,
        listTransitionStyle: ListTransitionStyle = .fade,
        topMoverDirection: TopMoverDirection = .biggestMove,
        marqueeSpeed: Double = 36.0,
        compactWidthOffset: Double = 20.0,
        displayStyle: IslandDisplayStyle = .auto,
        baseCurrency: AssetCurrency = .try,
        refreshIntervalSeconds: Int = 30,
        tickerRotationSeconds: Int = 4,
        hoverToExpand: Bool = true,
        hoverDelayMs: Int = 180,
        privacyMode: Bool = false,
        alertSoundEnabled: Bool = true,
        autoMoveAlertPercent: Double = 3.0,
        newsNotificationsEnabled: Bool = true,
        newsScope: NewsScope = .myAssetsAndMacro,
        newsFilterKeywords: String = "",
        enabledNewsSources: [NewsSource] = NewsSource.defaultSources,
        dataProvider: MarketDataProvider = .yahooFree,
        apiKey: String = "",
        simulationMode: Bool = false,
        preferredScreenName: String? = nil,
        isIslandVisible: Bool = true,
        pinnedSymbol: String? = "THYAO.IS",
        hasCompletedOnboarding: Bool = false,
        language: AppLanguage = .system
    ) {
        self.compactMode = compactMode
        self.listTransitionStyle = listTransitionStyle
        self.topMoverDirection = topMoverDirection
        self.marqueeSpeed = marqueeSpeed
        self.compactWidthOffset = compactWidthOffset
        self.displayStyle = displayStyle
        self.baseCurrency = baseCurrency
        self.refreshIntervalSeconds = refreshIntervalSeconds
        self.tickerRotationSeconds = tickerRotationSeconds
        self.hoverToExpand = hoverToExpand
        self.hoverDelayMs = hoverDelayMs
        self.privacyMode = privacyMode
        self.alertSoundEnabled = alertSoundEnabled
        self.autoMoveAlertPercent = autoMoveAlertPercent
        self.newsNotificationsEnabled = newsNotificationsEnabled
        self.newsScope = newsScope
        self.newsFilterKeywords = newsFilterKeywords
        self.enabledNewsSources = enabledNewsSources
        self.dataProvider = dataProvider
        self.apiKey = apiKey
        self.simulationMode = simulationMode
        self.preferredScreenName = preferredScreenName
        self.isIslandVisible = isIslandVisible
        self.pinnedSymbol = pinnedSymbol
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.language = language
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        compactMode = try c.decodeIfPresent(CompactDisplayMode.self, forKey: .compactMode) ?? defaults.compactMode
        listTransitionStyle = try c.decodeIfPresent(ListTransitionStyle.self, forKey: .listTransitionStyle) ?? defaults.listTransitionStyle
        topMoverDirection = try c.decodeIfPresent(TopMoverDirection.self, forKey: .topMoverDirection) ?? defaults.topMoverDirection
        marqueeSpeed = try c.decodeIfPresent(Double.self, forKey: .marqueeSpeed) ?? defaults.marqueeSpeed
        compactWidthOffset = try c.decodeIfPresent(Double.self, forKey: .compactWidthOffset) ?? defaults.compactWidthOffset
        displayStyle = try c.decodeIfPresent(IslandDisplayStyle.self, forKey: .displayStyle) ?? defaults.displayStyle
        baseCurrency = try c.decodeIfPresent(AssetCurrency.self, forKey: .baseCurrency) ?? defaults.baseCurrency
        refreshIntervalSeconds = try c.decodeIfPresent(Int.self, forKey: .refreshIntervalSeconds) ?? defaults.refreshIntervalSeconds
        tickerRotationSeconds = try c.decodeIfPresent(Int.self, forKey: .tickerRotationSeconds) ?? defaults.tickerRotationSeconds
        hoverToExpand = try c.decodeIfPresent(Bool.self, forKey: .hoverToExpand) ?? defaults.hoverToExpand
        hoverDelayMs = try c.decodeIfPresent(Int.self, forKey: .hoverDelayMs) ?? defaults.hoverDelayMs
        privacyMode = try c.decodeIfPresent(Bool.self, forKey: .privacyMode) ?? defaults.privacyMode
        alertSoundEnabled = try c.decodeIfPresent(Bool.self, forKey: .alertSoundEnabled) ?? defaults.alertSoundEnabled
        autoMoveAlertPercent = try c.decodeIfPresent(Double.self, forKey: .autoMoveAlertPercent) ?? defaults.autoMoveAlertPercent
        newsNotificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .newsNotificationsEnabled) ?? defaults.newsNotificationsEnabled
        newsScope = try c.decodeIfPresent(NewsScope.self, forKey: .newsScope) ?? defaults.newsScope
        newsFilterKeywords = try c.decodeIfPresent(String.self, forKey: .newsFilterKeywords) ?? defaults.newsFilterKeywords
        enabledNewsSources = try c.decodeIfPresent([NewsSource].self, forKey: .enabledNewsSources) ?? defaults.enabledNewsSources
        dataProvider = try c.decodeIfPresent(MarketDataProvider.self, forKey: .dataProvider) ?? defaults.dataProvider
        apiKey = try c.decodeIfPresent(String.self, forKey: .apiKey) ?? defaults.apiKey
        simulationMode = try c.decodeIfPresent(Bool.self, forKey: .simulationMode) ?? defaults.simulationMode
        preferredScreenName = try c.decodeIfPresent(String.self, forKey: .preferredScreenName)
        isIslandVisible = try c.decodeIfPresent(Bool.self, forKey: .isIslandVisible) ?? defaults.isIslandVisible
        pinnedSymbol = try c.decodeIfPresent(String.self, forKey: .pinnedSymbol) ?? defaults.pinnedSymbol
        hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? defaults.hasCompletedOnboarding
        language = try c.decodeIfPresent(AppLanguage.self, forKey: .language) ?? defaults.language
    }
}

public struct SymbolSearchResult: Identifiable, Hashable, Sendable {
    public var id: String { symbol }
    public var symbol: String
    public var displaySymbol: String
    public var name: String
    public var category: MarketCategory
    public var currency: AssetCurrency
    public var exchange: String

    public init(
        symbol: String,
        displaySymbol: String,
        name: String,
        category: MarketCategory,
        currency: AssetCurrency,
        exchange: String = ""
    ) {
        self.symbol = symbol
        self.displaySymbol = displaySymbol
        self.name = name
        self.category = category
        self.currency = currency
        self.exchange = exchange
    }

    public func toWatchlistItem() -> WatchlistItem {
        WatchlistItem(
            symbol: symbol,
            displaySymbol: displaySymbol,
            name: name,
            category: category,
            currency: currency
        )
    }
}

public enum TopMoverSelector {
    public static func selectTopMover(
        from items: [WatchlistItem],
        quotes: [String: MarketQuote],
        direction: TopMoverDirection
    ) -> (item: WatchlistItem, quote: MarketQuote)? {
        let pairs: [(WatchlistItem, MarketQuote)] = items.compactMap { item in
            guard let quote = quotes[item.symbol] else { return nil }
            return (item, quote)
        }
        guard !pairs.isEmpty else { return nil }

        switch direction {
        case .biggestMove:
            return pairs.max { abs($0.1.changePercent) < abs($1.1.changePercent) }
        case .topGainer:
            return pairs.max { $0.1.changePercent < $1.1.changePercent }
        case .topLoser:
            return pairs.min { $0.1.changePercent < $1.1.changePercent }
        }
    }
}

import Foundation

public final class MarketNewsService: Sendable {
    private let session: URLSession

    /// Tier-1 central bank & macroeconomic shock catalysts (never generic words like "borsa" or "dolar").
    private static let macroShockKeywords: [String] = [
        "faiz kararı", "faiz indirimi", "faiz artırımı", "politika faizi", "tcmb faiz",
        "merkez bankası faiz", "enflasyon verisi", "enflasyon açıklandı", "tüfe verisi",
        "kredi notu", "not artışı", "not indirimi", "fitch", "moody's", "devalüasyon",
        "devre kesici", "circuit breaker", "fed rate", "rate cut", "rate hike", "fomc",
        "cpi report", "inflation report", "interest rate decision", "tariff shock", "recession"
    ]

    /// High-impact corporate & market catalysts for individual assets & breaking moves.
    private static let highImpactKeywords: [String] = [
        "faiz kararı", "faiz indirimi", "faiz artırımı", "politika faizi", "tcmb faiz",
        "merkez bankası faiz", "enflasyon verisi", "enflasyon açıklandı", "tüfe", "üfe",
        "kredi notu", "not artışı", "not indirimi", "fitch", "moody's", "devre kesici",
        "bilanço", "finansal sonuç", "temettü", "bedelsiz", "sermaye artırımı", "halka arz",
        "satın alma", "birleşme", "kap bildirimi", "tavan", "taban", "çöküş", "sert düşüş",
        "sert yükseliş", "tarihi zirve", "rekor kırdı", "son dakika", "iflas",
        "fed rate", "rate cut", "rate hike", "fomc", "earnings", "quarterly results",
        "dividend", "stock split", "acquisition", "merger", "buyout", "bankruptcy",
        "etf approval", "sec approves", "sec sues", "circuit breaker", "plunge", "crash",
        "surges", "soars", "all-time high", "breaking:", "ipo", "guidance cut", "guidance raise"
    ]

    /// Common Turkish & global aliases so matching works even when news uses company names instead of ticker codes.
    private static let symbolAliases: [String: [String]] = [
        "THYAO": ["thyao", "türk hava yolları", "turk hava yollari", "thy"],
        "ASELS": ["asels", "aselsan"],
        "GARAN": ["garan", "garanti bbva", "garanti bankası"],
        "AKBNK": ["akbnk", "akbank"],
        "ISCTR": ["isctr", "iş bankası", "is bankasi"],
        "YKBNK": ["ykbnk", "yapı kredi", "yapi kredi"],
        "KCHOL": ["kchol", "koç holding", "koc holding"],
        "SAHOL": ["sahol", "sabancı holding", "sabanci holding"],
        "TUPRS": ["tuprs", "tüpraş", "tupras"],
        "SISE": ["sise", "şişecam", "sisecam"],
        "BIMAS": ["bimas", "bim birleşik"],
        "EREGL": ["eregl", "erdemir", "ereğli demir"],
        "FROTO": ["froto", "ford otosan"],
        "TOASO": ["toaso", "tofaş", "tofas"],
        "SASA": ["sasa polyester", "sasa"],
        "HEKTS": ["hekts", "hektaş", "hektas"],
        "TCELL": ["tcell", "turkcell"],
        "XU100": ["bist 100", "bist100", "xu100"],
        "AAPL": ["aapl", "apple"],
        "NVDA": ["nvda", "nvidia"],
        "MSFT": ["msft", "microsoft"],
        "TSLA": ["tsla", "tesla"],
        "AMZN": ["amzn", "amazon"],
        "GOOGL": ["googl", "alphabet", "google"],
        "META": ["meta platforms", "facebook", "meta"],
        "AMD": ["amd", "advanced micro"],
        "BTC": ["btc", "bitcoin"],
        "ETH": ["eth", "ethereum"],
        "SOL": ["solana"],
        "XRP": ["xrp", "ripple"],
        "GR.ALTIN": ["gram altın", "ons altın", "altın fiyatları", "altın rekor", "gold"],
        "ALTIN": ["ons altın", "gram altın", "altın fiyatları", "gold"],
        "USD/TRY": ["dolar/tl", "usd/try", "dolar kuru"],
        "EUR/TRY": ["euro/tl", "eur/try", "euro kuru"]
    ]

    public init(session: URLSession? = nil) {
        if let custom = session {
            self.session = custom
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 15
            config.httpAdditionalHeaders = [
                "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15",
                "Accept": "application/xml, application/rss+xml, application/json, text/xml, */*"
            ]
            self.session = URLSession(configuration: config)
        }
    }

    public func fetchNews(
        symbols: [String],
        assetNames: [String] = [],
        customKeywords: String = "",
        scope: NewsScope,
        sources: [NewsSource] = NewsSource.defaultSources
    ) async -> [MarketNewsItem] {
        let activeSources = sources.isEmpty ? NewsSource.defaultSources : sources
        var collected: [MarketNewsItem] = []

        await withTaskGroup(of: [MarketNewsItem].self) { group in
            for source in activeSources {
                if source == .yahooFinance {
                    let queries: [String]
                    switch scope {
                    case .myAssets, .myAssetsAndMacro:
                        let filtered = Array(symbols.filter { $0 != PopularSymbols.gramGoldSymbol }.prefix(6))
                        queries = filtered.isEmpty ? ["AAPL", "BTC-USD"] : filtered
                    case .allMarkets:
                        let base = ["BIST", "AAPL", "NVDA", "BTC-USD", "GC=F", "Federal Reserve"]
                        let extras = symbols.filter { $0 != PopularSymbols.gramGoldSymbol }.prefix(3)
                        queries = Array(Set(base + extras))
                    }
                    for query in queries {
                        group.addTask {
                            (try? await self.fetchYahooNews(query: query)) ?? []
                        }
                    }
                } else if let rssURL = source.rssURL {
                    group.addTask {
                        (try? await self.fetchRSSFeed(urlString: rssURL, source: source)) ?? []
                    }
                }
            }

            for await batch in group {
                collected.append(contentsOf: batch)
            }
        }

        let personalTokens = Self.buildPersonalizedTokens(
            symbols: symbols,
            assetNames: assetNames,
            customKeywords: customKeywords
        )

        // Annotate personalized relevance on every item
        let annotated: [MarketNewsItem] = collected.map { item in
            var copy = item
            copy.isPersonalizedMatch = Self.matchesPersonalizedTokens(item: item, tokens: personalTokens)
            return copy
        }

        // Filter feed according to user's selected scope
        let filtered: [MarketNewsItem]
        switch scope {
        case .myAssets:
            let matching = annotated.filter { $0.isPersonalizedMatch }
            filtered = matching.isEmpty ? annotated.filter { $0.isImportant } : matching
        case .myAssetsAndMacro:
            let matching = annotated.filter { $0.isPersonalizedMatch || Self.isMacroShockHeadline($0.title) }
            filtered = matching.isEmpty ? annotated : matching
        case .allMarkets:
            filtered = annotated
        }

        // Deduplicate & sort: personalized fresh headlines prioritized within same freshness band
        var seen = Set<String>()
        let unique = filtered.filter { item in
            let key = item.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return seen.insert(key).inserted
        }

        return unique
            .sorted { $0.publishedAt > $1.publishedAt }
            .prefix(30)
            .map { $0 }
    }

    private func fetchYahooNews(query: String) async throws -> [MarketNewsItem] {
        guard let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://query1.finance.yahoo.com/v1/finance/search?q=\(encoded)&quotesCount=0&newsCount=5") else {
            return []
        }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return []
        }

        return try Self.parseYahooNewsResponse(data: data, fallbackSymbol: query)
    }

    private func fetchRSSFeed(urlString: String, source: NewsSource) async throws -> [MarketNewsItem] {
        guard let url = URL(string: urlString) else { return [] }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            return []
        }
        return Self.parseRSSFeed(data: data, publisherName: source.title)
    }

    public static func isHighImpactHeadline(_ title: String) -> Bool {
        let lower = title.lowercased(with: Locale(identifier: "tr_TR"))
        return highImpactKeywords.contains { containsPhraseOrWord(lower, term: $0) }
    }

    public static func isMacroShockHeadline(_ title: String) -> Bool {
        let lower = title.lowercased(with: Locale(identifier: "tr_TR"))
        return macroShockKeywords.contains { containsPhraseOrWord(lower, term: $0) }
    }

    public static func buildPersonalizedTokens(
        symbols: [String],
        assetNames: [String],
        customKeywords: String
    ) -> Set<String> {
        var tokens = Set<String>()
        let trLocale = Locale(identifier: "tr_TR")

        for sym in symbols {
            let clean = PopularSymbols.cleanDisplaySymbol(for: sym)
            let upper = clean.uppercased()
            if clean.count >= 3 {
                tokens.insert(clean.lowercased(with: trLocale))
            }
            if let aliases = symbolAliases[upper] {
                for a in aliases { tokens.insert(a) }
            }
        }

        let stopWords: Set<String> = ["inc", "corp", "corporation", "holding", "a.ş", "a.s", "group", "limited", "ltd", "bank", "bankası", "trust", "etf", "usd", "try", "eur", "the", "and"]
        for name in assetNames {
            let lowered = name.lowercased(with: trLocale).trimmingCharacters(in: .whitespacesAndNewlines)
            if lowered.count >= 4 {
                tokens.insert(lowered)
            }
            let words = lowered.components(separatedBy: CharacterSet.alphanumerics.inverted)
            for w in words where w.count >= 4 && !stopWords.contains(w) {
                tokens.insert(w)
            }
        }

        let customParts = customKeywords.components(separatedBy: CharacterSet(charactersIn: ",;\n"))
        for part in customParts {
            let trimmed = part.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(with: trLocale)
            if trimmed.count >= 2 {
                tokens.insert(trimmed)
            }
        }

        return tokens
    }

    public static func matchesPersonalizedTokens(item: MarketNewsItem, tokens: Set<String>) -> Bool {
        guard !tokens.isEmpty else { return false }
        let trLocale = Locale(identifier: "tr_TR")
        if let rel = item.relatedSymbol?.lowercased(with: trLocale), tokens.contains(rel) {
            return true
        }
        let titleLower = item.title.lowercased(with: trLocale)
        return tokens.contains { containsPhraseOrWord(titleLower, term: $0) }
    }

    /// Strict notification eligibility gate so users ONLY get live popups for fresh, personally relevant or tier-1 critical news.
    public static func shouldNotify(
        item: MarketNewsItem,
        scope: NewsScope,
        now: Date = Date()
    ) -> Bool {
        // Ignore stale articles older than 45 minutes
        if now.timeIntervalSince(item.publishedAt) > 45 * 60 {
            return false
        }

        switch scope {
        case .myAssets:
            return item.isPersonalizedMatch && (item.isImportant || item.relatedSymbol != nil)
        case .myAssetsAndMacro:
            if item.isPersonalizedMatch {
                return item.isImportant || item.relatedSymbol != nil
            }
            return isMacroShockHeadline(item.title)
        case .allMarkets:
            return item.isImportant
        }
    }

    private static func containsPhraseOrWord(_ text: String, term: String) -> Bool {
        guard !term.isEmpty else { return false }
        if term.contains(" ") || term.contains("/") || term.contains("-") || term.contains(":") {
            return text.contains(term)
        }
        // For short single-word tickers (<= 4 chars like "thy", "amd", "ipo", "tüfe"), enforce word boundaries
        if term.count <= 4 {
            let escaped = NSRegularExpression.escapedPattern(for: term)
            return text.range(of: "(?<!\\p{L})\(escaped)(?!\\p{L})", options: .regularExpression) != nil
        }
        return text.contains(term)
    }

    public static func parseYahooNewsResponse(data: Data, fallbackSymbol: String? = nil) throws -> [MarketNewsItem] {
        let decoded = try JSONDecoder().decode(YahooNewsSearchResponse.self, from: data)
        let items = decoded.news ?? []

        return items.compactMap { raw in
            guard let title = raw.title, !title.isEmpty,
                  let link = raw.link, !link.isEmpty else { return nil }
            let id = raw.uuid ?? link
            let date = raw.providerPublishTime.map { Date(timeIntervalSince1970: TimeInterval($0)) } ?? Date()
            let symbol = raw.relatedTickers?.first ?? fallbackSymbol

            return MarketNewsItem(
                id: id,
                title: title,
                publisher: raw.publisher ?? "Yahoo Finance",
                link: link,
                publishedAt: date,
                relatedSymbol: symbol.map { PopularSymbols.cleanDisplaySymbol(for: $0) },
                isImportant: isHighImpactHeadline(title)
            )
        }
    }

    public static func parseRSSFeed(data: Data, publisherName: String) -> [MarketNewsItem] {
        let parserDelegate = RSSXMLDelegate(publisherName: publisherName)
        let parser = XMLParser(data: data)
        parser.delegate = parserDelegate
        parser.parse()
        return parserDelegate.items
    }

    public static func sampleNewsFeed() -> [MarketNewsItem] {
        let now = Date()
        return [
            MarketNewsItem(
                id: "sim-news-1",
                title: "BIST 100 gün içinde güçlü alımlarla direnç bölgesini test ediyor",
                publisher: "BloombergHT",
                link: "https://www.bloomberght.com",
                publishedAt: now.addingTimeInterval(-180),
                relatedSymbol: "BIST100",
                isImportant: true
            ),
            MarketNewsItem(
                id: "sim-news-2",
                title: "Fed üyelerinden faiz patikası ve enflasyon görünümü mesajları",
                publisher: "CNBC Finance",
                link: "https://www.cnbc.com/markets/",
                publishedAt: now.addingTimeInterval(-640),
                relatedSymbol: "S&P 500",
                isImportant: true
            ),
            MarketNewsItem(
                id: "sim-news-3",
                title: "Ons Altın ve USD/TRY hareketiyle Gram Altın yeni zirveye yaklaştı",
                publisher: "Investing.com TR",
                link: "https://tr.investing.com",
                publishedAt: now.addingTimeInterval(-1400),
                relatedSymbol: "GR.ALTIN",
                isImportant: true
            ),
            MarketNewsItem(
                id: "sim-news-4",
                title: "Bitcoin kurumsal ETF girişleriyle hacmini artırdı",
                publisher: "CoinDesk",
                link: "https://www.coindesk.com",
                publishedAt: now.addingTimeInterval(-2500),
                relatedSymbol: "BTC",
                isImportant: true
            ),
            MarketNewsItem(
                id: "sim-news-5",
                title: "NVIDIA yeni yapay zeka veri merkezi çipleri için talep güncellemesi paylaştı",
                publisher: "Yahoo Finance",
                link: "https://finance.yahoo.com/quote/NVDA",
                publishedAt: now.addingTimeInterval(-3900),
                relatedSymbol: "NVDA",
                isImportant: true
            )
        ]
    }
}

// MARK: - RSS XML Parser

private final class RSSXMLDelegate: NSObject, XMLParserDelegate {
    let publisherName: String
    var items: [MarketNewsItem] = []

    private var insideItem = false
    private var currentElement = ""
    private var currentTitle = ""
    private var currentLink = ""
    private var currentPubDate = ""
    private var currentGuid = ""

    private static let rfc822Formatters: [DateFormatter] = {
        let formats = [
            "EEE, dd MMM yyyy HH:mm:ss Z",
            "EEE, dd MMM yyyy HH:mm:ss zzz",
            "yyyy-MM-dd'T'HH:mm:ssZ",
            "yyyy-MM-dd'T'HH:mm:ss.SSSZ"
        ]
        return formats.map { fmt in
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            df.dateFormat = fmt
            return df
        }
    }()

    init(publisherName: String) {
        self.publisherName = publisherName
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let lower = elementName.lowercased()
        currentElement = lower
        if lower == "item" || lower == "entry" {
            insideItem = true
            currentTitle = ""
            currentLink = ""
            currentPubDate = ""
            currentGuid = ""
        } else if insideItem && lower == "link", let href = attributeDict["href"], !href.isEmpty {
            currentLink = href
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard insideItem else { return }
        switch currentElement {
        case "title": currentTitle += string
        case "link": currentLink += string
        case "pubdate", "published", "updated": currentPubDate += string
        case "guid", "id": currentGuid += string
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let lower = elementName.lowercased()
        if lower == "item" || lower == "entry" {
            insideItem = false
            let cleanTitle = currentTitle
                .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanLink = currentLink.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanTitle.isEmpty, !cleanLink.isEmpty else { return }

            let parsedDate = parseDate(currentPubDate.trimmingCharacters(in: .whitespacesAndNewlines)) ?? Date()
            let id = currentGuid.trimmingCharacters(in: .whitespacesAndNewlines)

            items.append(
                MarketNewsItem(
                    id: id.isEmpty ? cleanLink : id,
                    title: cleanTitle,
                    publisher: publisherName,
                    link: cleanLink,
                    publishedAt: parsedDate,
                    relatedSymbol: nil,
                    isImportant: MarketNewsService.isHighImpactHeadline(cleanTitle)
                )
            )
        }
    }

    private func parseDate(_ raw: String) -> Date? {
        guard !raw.isEmpty else { return nil }
        for formatter in Self.rfc822Formatters {
            if let date = formatter.date(from: raw) {
                return date
            }
        }
        return nil
    }
}

private struct YahooNewsSearchResponse: Decodable {
    let news: [YahooNewsDTO]?
}

private struct YahooNewsDTO: Decodable {
    let uuid: String?
    let title: String?
    let publisher: String?
    let link: String?
    let providerPublishTime: Int?
    let relatedTickers: [String]?
}

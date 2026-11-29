import Foundation

public final class MarketNewsService: Sendable {
    private let session: URLSession

    private static let highImpactKeywords: [String] = [
        "fed", "fomc", "inflation", "enflasyon", "faiz", "tcmb", "rate", "cut", "hike",
        "earnings", "bilanço", "temettü", "dividend", "merger", "acquisition", "sec",
        "etf", "rally", "plunge", "surge", "crash", "record", "rekora", "rekor", "tariffs",
        "gdp", "cpi", "ppi", "jobs", "gold", "altın", "bitcoin", "breaking", "son dakika",
        "bist", "dolar", "merkez bankası", "ekonomi", "borsa", "yükseliş", "düşüş"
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
                    case .myAssets:
                        let filtered = Array(symbols.filter { $0 != PopularSymbols.gramGoldSymbol }.prefix(5))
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

        // If user selected "myAssets" scope, prioritize/filter RSS items matching user assets when available
        let filtered: [MarketNewsItem]
        if scope == .myAssets && !symbols.isEmpty {
            let cleanTokens = Set(symbols.map { PopularSymbols.cleanDisplaySymbol(for: $0).lowercased() })
            let matching = collected.filter { item in
                if let sym = item.relatedSymbol?.lowercased(), cleanTokens.contains(sym) {
                    return true
                }
                let lowerTitle = item.title.lowercased()
                return cleanTokens.contains { $0.count >= 3 && lowerTitle.contains($0) }
            }
            filtered = matching.isEmpty ? collected : matching
        } else {
            filtered = collected
        }

        // Deduplicate & sort newest first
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
        let lower = title.lowercased()
        return highImpactKeywords.contains { lower.contains($0) }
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

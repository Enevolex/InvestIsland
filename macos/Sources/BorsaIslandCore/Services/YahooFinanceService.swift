import Foundation

public enum MarketDataError: Error, LocalizedError, Sendable {
    case invalidURL
    case invalidResponse
    case noData
    case rateLimited
    case invalidAPIKey(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL: return "Geçersiz piyasa URL'i."
        case .invalidResponse: return "Piyasa sunucusundan geçersiz yanıt alındı."
        case .noData: return "Sembol için fiyat verisi bulunamadı."
        case .rateLimited: return "İstek limiti aşıldı, birazdan tekrar denenecek."
        case .invalidAPIKey(let msg): return msg
        }
    }
}

public final class YahooFinanceService: Sendable {
    private let session: URLSession
    private let hosts = ["query1.finance.yahoo.com", "query2.finance.yahoo.com"]

    public init(session: URLSession? = nil) {
        if let custom = session {
            self.session = custom
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 10
            config.timeoutIntervalForResource = 15
            config.httpAdditionalHeaders = [
                "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_5) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15",
                "Accept": "application/json"
            ]
            self.session = URLSession(configuration: config)
        }
    }

    public func fetchQuotes(
        symbols: [String],
        provider: MarketDataProvider = .yahooFree,
        apiKey: String = ""
    ) async -> [String: MarketQuote] {
        var fetchSet = Set(symbols)
        let needsGramGold = fetchSet.remove(PopularSymbols.gramGoldSymbol) != nil

        fetchSet.insert(PopularSymbols.usdTrySymbol)
        fetchSet.insert(PopularSymbols.eurTrySymbol)
        if needsGramGold {
            fetchSet.insert(PopularSymbols.goldOunceSymbol)
        }

        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let activeProvider: MarketDataProvider = (provider != .yahooFree && !trimmedKey.isEmpty) ? provider : .yahooFree

        var results: [String: MarketQuote] = [:]

        await withTaskGroup(of: (String, MarketQuote?).self) { group in
            for symbol in fetchSet {
                group.addTask {
                    let quote = await self.fetchSingleQuote(
                        symbol: symbol,
                        provider: activeProvider,
                        apiKey: trimmedKey
                    )
                    return (symbol, quote)
                }
            }

            for await (symbol, quote) in group {
                if let quote {
                    results[symbol] = quote
                }
            }
        }

        if needsGramGold,
           let goldOunce = results[PopularSymbols.goldOunceSymbol],
           let usdTry = results[PopularSymbols.usdTrySymbol] {
            results[PopularSymbols.gramGoldSymbol] = Self.computeGramGoldQuote(
                goldOunce: goldOunce,
                usdTry: usdTry
            )
        }

        return results
    }

    private func fetchSingleQuote(
        symbol: String,
        provider: MarketDataProvider,
        apiKey: String
    ) async -> MarketQuote? {
        // Always fetch Yahoo sparkline as baseline or fallback; overlay real-time API price when configured!
        let yahooBaseline = try? await fetchChartQuote(symbol: symbol, range: .day)

        switch provider {
        case .yahooFree:
            return yahooBaseline

        case .twelveData:
            if let live = try? await fetchTwelveDataQuote(symbol: symbol, apiKey: apiKey, fallbackSparkline: yahooBaseline?.sparkline ?? []) {
                return live
            }
            return yahooBaseline

        case .finnhub:
            if let live = try? await fetchFinnhubQuote(symbol: symbol, apiKey: apiKey, fallbackSparkline: yahooBaseline?.sparkline ?? []) {
                return live
            }
            return yahooBaseline

        case .alphaVantage:
            if let live = try? await fetchAlphaVantageQuote(symbol: symbol, apiKey: apiKey, fallbackSparkline: yahooBaseline?.sparkline ?? []) {
                return live
            }
            return yahooBaseline
        }
    }

    // MARK: - API Connection Test

    public func testAPIConnection(provider: MarketDataProvider, apiKey: String) async -> (success: Bool, message: String) {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if provider == .yahooFree {
            do {
                let q = try await fetchChartQuote(symbol: "AAPL", range: .day)
                return (true, "Yahoo Finance aktif (AAPL: $\(String(format: "%.2f", q.price)) · Gecikmeli)")
            } catch {
                return (false, "Yahoo Finance bağlantı hatası: \(error.localizedDescription)")
            }
        }

        guard !key.isEmpty else {
            return (false, "Lütfen geçerli bir API anahtarı girin.")
        }

        do {
            switch provider {
            case .twelveData:
                let q = try await fetchTwelveDataQuote(symbol: "AAPL", apiKey: key, fallbackSparkline: [])
                return (true, "Twelve Data bağlantısı başarılı! Canlı AAPL: $\(String(format: "%.2f", q.price))")
            case .finnhub:
                let q = try await fetchFinnhubQuote(symbol: "AAPL", apiKey: key, fallbackSparkline: [])
                return (true, "Finnhub bağlantısı başarılı! Canlı AAPL: $\(String(format: "%.2f", q.price))")
            case .alphaVantage:
                let q = try await fetchAlphaVantageQuote(symbol: "AAPL", apiKey: key, fallbackSparkline: [])
                return (true, "Alpha Vantage bağlantısı başarılı! Canlı AAPL: $\(String(format: "%.2f", q.price))")
            case .yahooFree:
                return (true, "Yahoo Finance aktif.")
            }
        } catch {
            return (false, "API doğrulama başarısız: \(error.localizedDescription)")
        }
    }

    // MARK: - Real-Time Provider Adapters

    public static func mapSymbolForTwelveData(_ yahooSymbol: String) -> String {
        let upper = yahooSymbol.uppercased()
        if upper.hasSuffix(".IS") {
            return "\(upper.dropLast(3)):BIST"
        }
        if upper.hasSuffix("-USD") {
            return "\(upper.dropLast(4))/USD"
        }
        if upper.hasSuffix("=X") {
            let core = String(upper.dropLast(2))
            if core.count == 6 {
                return "\(core.prefix(3))/\(core.suffix(3))"
            }
        }
        return upper
    }

    private func fetchTwelveDataQuote(symbol: String, apiKey: String, fallbackSparkline: [Double]) async throws -> MarketQuote {
        let mapped = Self.mapSymbolForTwelveData(symbol)
        guard let encodedSym = mapped.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://api.twelvedata.com/quote?symbol=\(encodedSym)&apikey=\(encodedKey)") else {
            throw MarketDataError.invalidURL
        }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw MarketDataError.invalidResponse
        }

        let dto = try JSONDecoder().decode(TwelveDataQuoteDTO.self, from: data)
        if let status = dto.status, status.lowercased() == "error" {
            throw MarketDataError.invalidAPIKey(dto.message ?? "Twelve Data API hatası")
        }

        guard let priceStr = dto.close, let price = Double(priceStr), price > 0 else {
            throw MarketDataError.noData
        }
        let prev = dto.previous_close.flatMap(Double.init) ?? price
        var spark = fallbackSparkline
        if !spark.isEmpty { spark[spark.count - 1] = price } else { spark = [prev, price] }

        return MarketQuote(
            symbol: symbol,
            price: price,
            previousClose: prev,
            dayHigh: dto.high.flatMap(Double.init),
            dayLow: dto.low.flatMap(Double.init),
            currency: AssetCurrency.from(code: dto.currency ?? (symbol.hasSuffix(".IS") ? "TRY" : "USD")),
            marketState: (dto.is_market_open ?? true) ? "REGULAR" : "CLOSED",
            sparkline: spark,
            isDelayed: false,
            providerName: "Twelve Data",
            updatedAt: Date()
        )
    }

    public static func mapSymbolForFinnhub(_ yahooSymbol: String) -> String? {
        let upper = yahooSymbol.uppercased()
        if upper.hasSuffix(".IS") || upper.hasPrefix("^") || upper.hasSuffix("=F") || upper.hasSuffix("=X") {
            return nil // Fallback to Yahoo for BIST/futures/indices
        }
        if upper.hasSuffix("-USD") {
            return "BINANCE:\(upper.dropLast(4))USDT"
        }
        return upper
    }

    private func fetchFinnhubQuote(symbol: String, apiKey: String, fallbackSparkline: [Double]) async throws -> MarketQuote {
        guard let mapped = Self.mapSymbolForFinnhub(symbol),
              let encodedSym = mapped.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://finnhub.io/api/v1/quote?symbol=\(encodedSym)&token=\(encodedKey)") else {
            throw MarketDataError.noData
        }

        let (data, response) = try await session.data(from: url)
        if let http = response as? HTTPURLResponse {
            if http.statusCode == 401 || http.statusCode == 403 {
                throw MarketDataError.invalidAPIKey("Finnhub API anahtarı geçersiz.")
            }
            guard (200...299).contains(http.statusCode) else { throw MarketDataError.invalidResponse }
        }

        let dto = try JSONDecoder().decode(FinnhubQuoteDTO.self, from: data)
        guard let price = dto.c, price > 0 else { throw MarketDataError.noData }
        let prev = (dto.pc ?? 0) > 0 ? dto.pc! : price
        var spark = fallbackSparkline
        if !spark.isEmpty { spark[spark.count - 1] = price } else { spark = [prev, price] }

        return MarketQuote(
            symbol: symbol,
            price: price,
            previousClose: prev,
            dayHigh: dto.h,
            dayLow: dto.l,
            currency: .usd,
            marketState: "REGULAR",
            sparkline: spark,
            isDelayed: false,
            providerName: "Finnhub",
            updatedAt: Date()
        )
    }

    private func fetchAlphaVantageQuote(symbol: String, apiKey: String, fallbackSparkline: [Double]) async throws -> MarketQuote {
        let upper = symbol.uppercased()
        if upper.hasPrefix("^") || upper.hasSuffix("=F") || upper.hasSuffix("=X") || upper.hasSuffix("-USD") {
            throw MarketDataError.noData
        }
        guard let encodedSym = upper.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let encodedKey = apiKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://www.alphavantage.co/query?function=GLOBAL_QUOTE&symbol=\(encodedSym)&apikey=\(encodedKey)") else {
            throw MarketDataError.invalidURL
        }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw MarketDataError.invalidResponse
        }

        let dto = try JSONDecoder().decode(AlphaVantageResponseDTO.self, from: data)
        if let err = dto.errorMessage ?? dto.information {
            throw MarketDataError.invalidAPIKey(err)
        }
        guard let q = dto.globalQuote,
              let priceStr = q.price, let price = Double(priceStr), price > 0 else {
            throw MarketDataError.noData
        }
        let prev = q.previousClose.flatMap(Double.init) ?? price
        var spark = fallbackSparkline
        if !spark.isEmpty { spark[spark.count - 1] = price } else { spark = [prev, price] }

        return MarketQuote(
            symbol: symbol,
            price: price,
            previousClose: prev,
            dayHigh: q.high.flatMap(Double.init),
            dayLow: q.low.flatMap(Double.init),
            currency: upper.hasSuffix(".IS") ? .try : .usd,
            marketState: "REGULAR",
            sparkline: spark,
            isDelayed: false,
            providerName: "Alpha Vantage",
            updatedAt: Date()
        )
    }

    // MARK: - Yahoo Finance Free Endpoints

    public func fetchSparkline(symbol: String, range: ChartRange) async throws -> [Double] {
        if symbol == PopularSymbols.gramGoldSymbol {
            async let goldTask = fetchChartQuote(symbol: PopularSymbols.goldOunceSymbol, range: range)
            async let fxTask = fetchChartQuote(symbol: PopularSymbols.usdTrySymbol, range: range)
            let (gold, fx) = try await (goldTask, fxTask)
            return Self.computeGramGoldQuote(goldOunce: gold, usdTry: fx).sparkline
        }
        let quote = try await fetchChartQuote(symbol: symbol, range: range)
        return quote.sparkline
    }

    public func fetchChartQuote(symbol: String, range: ChartRange = .day) async throws -> MarketQuote {
        guard let encoded = symbol.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw MarketDataError.invalidURL
        }

        var lastError: Error = MarketDataError.noData

        for host in hosts {
            let urlString = "https://\(host)/v8/finance/chart/\(encoded)?interval=\(range.yahooInterval)&range=\(range.rawValue)&includePrePost=false"
            guard let url = URL(string: urlString) else { continue }

            do {
                let (data, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse {
                    if http.statusCode == 429 {
                        lastError = MarketDataError.rateLimited
                        continue
                    }
                    guard (200...299).contains(http.statusCode) else {
                        lastError = MarketDataError.invalidResponse
                        continue
                    }
                }
                return try Self.parseChartResponse(data: data, requestedSymbol: symbol)
            } catch {
                lastError = error
                continue
            }
        }

        throw lastError
    }

    public func searchSymbols(query: String) async -> [SymbolSearchResult] {
        let localMatches = PopularSymbols.searchLocal(query: query)
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return localMatches }

        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://query1.finance.yahoo.com/v1/finance/search?q=\(encoded)&quotesCount=12&newsCount=0") else {
            return localMatches
        }

        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return localMatches
            }
            let decoded = try JSONDecoder().decode(YahooSearchResponse.self, from: data)
            let remote: [SymbolSearchResult] = (decoded.quotes ?? []).compactMap { item in
                guard let sym = item.symbol, !sym.isEmpty else { return nil }
                let category = PopularSymbols.inferCategory(
                    symbol: sym,
                    quoteType: item.quoteType,
                    exchange: item.exchange
                )
                let currency: AssetCurrency = category == .bist ? .try : (sym.uppercased().contains("TRY") ? .try : .usd)
                let name = item.shortname ?? item.longname ?? sym
                return SymbolSearchResult(
                    symbol: sym,
                    displaySymbol: PopularSymbols.cleanDisplaySymbol(for: sym),
                    name: name,
                    category: category,
                    currency: currency,
                    exchange: item.exchDisp ?? item.exchange ?? category.title
                )
            }

            var seen = Set<String>()
            var merged: [SymbolSearchResult] = []
            for item in localMatches + remote {
                if seen.insert(item.symbol.uppercased()).inserted {
                    merged.append(item)
                }
            }
            return merged
        } catch {
            return localMatches
        }
    }

    public static func computeGramGoldQuote(goldOunce: MarketQuote, usdTry: MarketQuote) -> MarketQuote {
        let gramPrice = (goldOunce.price * usdTry.price) / PopularSymbols.troyOunceGrams
        let gramPrevClose = (goldOunce.previousClose * usdTry.previousClose) / PopularSymbols.troyOunceGrams

        let sparkline: [Double]
        if !goldOunce.sparkline.isEmpty && !usdTry.sparkline.isEmpty {
            let targetCount = min(goldOunce.sparkline.count, usdTry.sparkline.count)
            let gPoints = resample(goldOunce.sparkline, to: targetCount)
            let fxPoints = resample(usdTry.sparkline, to: targetCount)
            sparkline = zip(gPoints, fxPoints).map { ($0 * $1) / PopularSymbols.troyOunceGrams }
        } else if !goldOunce.sparkline.isEmpty {
            sparkline = goldOunce.sparkline.map { ($0 * usdTry.price) / PopularSymbols.troyOunceGrams }
        } else {
            sparkline = [gramPrevClose, gramPrice]
        }

        let dayHigh: Double? = {
            if let gh = goldOunce.dayHigh, let fh = usdTry.dayHigh {
                return (gh * fh) / PopularSymbols.troyOunceGrams
            }
            return sparkline.max()
        }()

        let dayLow: Double? = {
            if let gl = goldOunce.dayLow, let fl = usdTry.dayLow {
                return (gl * fl) / PopularSymbols.troyOunceGrams
            }
            return sparkline.min()
        }()

        return MarketQuote(
            symbol: PopularSymbols.gramGoldSymbol,
            price: gramPrice,
            previousClose: gramPrevClose,
            dayHigh: dayHigh,
            dayLow: dayLow,
            currency: .try,
            marketState: goldOunce.marketState,
            sparkline: sparkline,
            isDelayed: goldOunce.isDelayed || usdTry.isDelayed,
            providerName: goldOunce.providerName,
            updatedAt: max(goldOunce.updatedAt, usdTry.updatedAt)
        )
    }

    public static func parseChartResponse(data: Data, requestedSymbol: String) throws -> MarketQuote {
        let decoded = try JSONDecoder().decode(YahooChartResponse.self, from: data)
        guard let result = decoded.chart.result?.first else {
            throw MarketDataError.noData
        }

        let meta = result.meta
        let closes = result.indicators?.quote?.first?.close?.compactMap { $0 } ?? []
        let price = meta.regularMarketPrice ?? closes.last ?? 0
        guard price > 0 else {
            throw MarketDataError.noData
        }

        let previousClose = meta.chartPreviousClose ?? meta.previousClose ?? closes.first ?? price
        let sparkline = downsample(closes.isEmpty ? [previousClose, price] : closes, maxPoints: 36)

        return MarketQuote(
            symbol: requestedSymbol,
            price: price,
            previousClose: previousClose,
            dayHigh: meta.regularMarketDayHigh ?? closes.max(),
            dayLow: meta.regularMarketDayLow ?? closes.min(),
            currency: AssetCurrency.from(code: meta.currency),
            marketState: meta.marketState ?? "REGULAR",
            sparkline: sparkline,
            isDelayed: true,
            providerName: "Yahoo Finance",
            updatedAt: Date()
        )
    }

    public static func downsample(_ points: [Double], maxPoints: Int) -> [Double] {
        guard points.count > maxPoints, maxPoints >= 2 else { return points }
        var output: [Double] = []
        output.reserveCapacity(maxPoints)
        let step = Double(points.count - 1) / Double(maxPoints - 1)
        for i in 0..<maxPoints {
            let idx = Int((Double(i) * step).rounded())
            output.append(points[min(idx, points.count - 1)])
        }
        return output
    }

    private static func resample(_ points: [Double], to count: Int) -> [Double] {
        guard count > 0, !points.isEmpty else { return [] }
        if points.count == count { return points }
        return downsample(points, maxPoints: count)
    }
}

// MARK: - DTOs

private struct TwelveDataQuoteDTO: Decodable {
    let status: String?
    let message: String?
    let close: String?
    let previous_close: String?
    let high: String?
    let low: String?
    let currency: String?
    let is_market_open: Bool?
}

private struct FinnhubQuoteDTO: Decodable {
    let c: Double?
    let h: Double?
    let l: Double?
    let pc: Double?
}

private struct AlphaVantageResponseDTO: Decodable {
    let globalQuote: AlphaVantageQuoteDTO?
    let errorMessage: String?
    let information: String?

    enum CodingKeys: String, CodingKey {
        case globalQuote = "Global Quote"
        case errorMessage = "Error Message"
        case information = "Information"
    }
}

private struct AlphaVantageQuoteDTO: Decodable {
    let price: String?
    let previousClose: String?
    let high: String?
    let low: String?

    enum CodingKeys: String, CodingKey {
        case price = "05. price"
        case previousClose = "08. previous close"
        case high = "03. high"
        case low = "04. low"
    }
}

private struct YahooChartResponse: Decodable {
    let chart: YahooChartContainer
}

private struct YahooChartContainer: Decodable {
    let result: [YahooChartResult]?
}

private struct YahooChartResult: Decodable {
    let meta: YahooChartMeta
    let indicators: YahooChartIndicators?
}

private struct YahooChartMeta: Decodable {
    let currency: String?
    let symbol: String?
    let regularMarketPrice: Double?
    let chartPreviousClose: Double?
    let previousClose: Double?
    let regularMarketDayHigh: Double?
    let regularMarketDayLow: Double?
    let marketState: String?
}

private struct YahooChartIndicators: Decodable {
    let quote: [YahooChartQuoteSeries]?
}

private struct YahooChartQuoteSeries: Decodable {
    let close: [Double?]?
}

private struct YahooSearchResponse: Decodable {
    let quotes: [YahooSearchQuote]?
}

private struct YahooSearchQuote: Decodable {
    let symbol: String?
    let shortname: String?
    let longname: String?
    let quoteType: String?
    let exchange: String?
    let exchDisp: String?
}

// MARK: - Live Simulation Generator

public enum MarketSimulationEngine {
    private static let baselinePrices: [String: (price: Double, currency: AssetCurrency)] = [
        "THYAO.IS": (314.50, .try),
        "ASELS.IS": (82.40, .try),
        "GARAN.IS": (136.80, .try),
        "BIMAS.IS": (542.00, .try),
        "KCHOL.IS": (198.20, .try),
        "TUPRS.IS": (162.40, .try),
        "SISE.IS": (44.80, .try),
        "EREGL.IS": (25.10, .try),
        "AKBNK.IS": (68.50, .try),
        "FROTO.IS": (1045.00, .try),
        "XU100.IS": (10420.50, .try),
        "AAPL": (234.60, .usd),
        "NVDA": (146.20, .usd),
        "MSFT": (448.10, .usd),
        "TSLA": (338.40, .usd),
        "AMZN": (212.80, .usd),
        "GOOGL": (182.30, .usd),
        "META": (602.50, .usd),
        "^GSPC": (6045.20, .usd),
        "^IXIC": (19420.80, .usd),
        "BTC-USD": (96450.00, .usd),
        "ETH-USD": (3580.00, .usd),
        "SOL-USD": (236.40, .usd),
        "XRP-USD": (2.15, .usd),
        "AVAX-USD": (44.20, .usd),
        "USDTRY=X": (36.45, .try),
        "EURTRY=X": (39.15, .try),
        "GC=F": (2740.00, .usd),
        "SI=F": (31.80, .usd),
        "BZ=F": (74.20, .usd)
    ]

    public static func nextTick(
        symbols: [String],
        previousQuotes: [String: MarketQuote]
    ) -> [String: MarketQuote] {
        var next = previousQuotes
        var targetSymbols = Set(symbols)
        let needsGram = targetSymbols.remove(PopularSymbols.gramGoldSymbol) != nil
        targetSymbols.insert(PopularSymbols.usdTrySymbol)
        targetSymbols.insert(PopularSymbols.eurTrySymbol)
        if needsGram {
            targetSymbols.insert(PopularSymbols.goldOunceSymbol)
        }

        for symbol in targetSymbols {
            if let existing = previousQuotes[symbol] {
                let volatility = symbol.hasSuffix("-USD") ? 0.0065 : (symbol.hasSuffix("=X") ? 0.0012 : 0.0038)
                let deltaPct = Double.random(in: -volatility...volatility)
                let newPrice = max(0.0001, existing.price * (1.0 + deltaPct))
                var spark = existing.sparkline
                spark.append(newPrice)
                if spark.count > 36 { spark.removeFirst(spark.count - 36) }
                let high = max(existing.dayHigh ?? newPrice, newPrice)
                let low = min(existing.dayLow ?? newPrice, newPrice)
                next[symbol] = MarketQuote(
                    symbol: symbol,
                    price: newPrice,
                    previousClose: existing.previousClose,
                    dayHigh: high,
                    dayLow: low,
                    currency: existing.currency,
                    marketState: "REGULAR",
                    sparkline: spark,
                    isDelayed: false,
                    providerName: "Demo",
                    updatedAt: Date()
                )
            } else {
                let seed = baselinePrices[symbol] ?? (100.0, symbol.hasSuffix(".IS") ? .try : .usd)
                let prevClose = seed.price * (1.0 + Double.random(in: -0.025...0.025))
                var spark: [Double] = []
                var cursor = prevClose
                for _ in 0..<24 {
                    cursor = max(0.0001, cursor * (1.0 + Double.random(in: -0.004...0.0042)))
                    spark.append(cursor)
                }
                let finalPrice = spark.last ?? seed.price
                next[symbol] = MarketQuote(
                    symbol: symbol,
                    price: finalPrice,
                    previousClose: prevClose,
                    dayHigh: spark.max(),
                    dayLow: spark.min(),
                    currency: seed.currency,
                    marketState: "REGULAR",
                    sparkline: spark,
                    isDelayed: false,
                    providerName: "Demo",
                    updatedAt: Date()
                )
            }
        }

        if needsGram,
           let gold = next[PopularSymbols.goldOunceSymbol],
           let fx = next[PopularSymbols.usdTrySymbol] {
            next[PopularSymbols.gramGoldSymbol] = YahooFinanceService.computeGramGoldQuote(goldOunce: gold, usdTry: fx)
        }

        return next
    }
}

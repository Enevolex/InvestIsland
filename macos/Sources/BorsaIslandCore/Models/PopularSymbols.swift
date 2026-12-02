import Foundation

public enum PopularSymbols {
    public static let gramGoldSymbol = "GRAM-ALTIN"
    public static let usdTrySymbol = "USDTRY=X"
    public static let eurTrySymbol = "EURTRY=X"
    public static let goldOunceSymbol = "GC=F"
    public static let troyOunceGrams: Double = 31.1034768

    public static let all: [WatchlistItem] = [
        // BIST
        WatchlistItem(symbol: "THYAO.IS", displaySymbol: "THYAO", name: "Türk Hava Yolları", category: .bist, currency: .try),
        WatchlistItem(symbol: "ASELS.IS", displaySymbol: "ASELS", name: "Aselsan", category: .bist, currency: .try),
        WatchlistItem(symbol: "GARAN.IS", displaySymbol: "GARAN", name: "Garanti BBVA", category: .bist, currency: .try),
        WatchlistItem(symbol: "BIMAS.IS", displaySymbol: "BIMAS", name: "BİM Mağazalar", category: .bist, currency: .try),
        WatchlistItem(symbol: "KCHOL.IS", displaySymbol: "KCHOL", name: "Koç Holding", category: .bist, currency: .try),
        WatchlistItem(symbol: "TUPRS.IS", displaySymbol: "TUPRS", name: "Tüpraş", category: .bist, currency: .try),
        WatchlistItem(symbol: "SISE.IS", displaySymbol: "SISE", name: "Şişecam", category: .bist, currency: .try),
        WatchlistItem(symbol: "EREGL.IS", displaySymbol: "EREGL", name: "Erdemir", category: .bist, currency: .try),
        WatchlistItem(symbol: "AKBNK.IS", displaySymbol: "AKBNK", name: "Akbank", category: .bist, currency: .try),
        WatchlistItem(symbol: "FROTO.IS", displaySymbol: "FROTO", name: "Ford Otosan", category: .bist, currency: .try),
        WatchlistItem(symbol: "XU100.IS", displaySymbol: "BIST100", name: "BIST 100 Endeksi", category: .bist, currency: .try),

        // ABD
        WatchlistItem(symbol: "AAPL", displaySymbol: "AAPL", name: "Apple Inc.", category: .us, currency: .usd),
        WatchlistItem(symbol: "NVDA", displaySymbol: "NVDA", name: "NVIDIA Corp.", category: .us, currency: .usd),
        WatchlistItem(symbol: "MSFT", displaySymbol: "MSFT", name: "Microsoft Corp.", category: .us, currency: .usd),
        WatchlistItem(symbol: "TSLA", displaySymbol: "TSLA", name: "Tesla Inc.", category: .us, currency: .usd),
        WatchlistItem(symbol: "AMZN", displaySymbol: "AMZN", name: "Amazon.com Inc.", category: .us, currency: .usd),
        WatchlistItem(symbol: "GOOGL", displaySymbol: "GOOGL", name: "Alphabet Inc.", category: .us, currency: .usd),
        WatchlistItem(symbol: "META", displaySymbol: "META", name: "Meta Platforms", category: .us, currency: .usd),
        WatchlistItem(symbol: "^GSPC", displaySymbol: "S&P 500", name: "S&P 500 Endeksi", category: .us, currency: .usd),
        WatchlistItem(symbol: "^IXIC", displaySymbol: "NASDAQ", name: "NASDAQ Composite", category: .us, currency: .usd),

        // Kripto
        WatchlistItem(symbol: "BTC-USD", displaySymbol: "BTC", name: "Bitcoin", category: .crypto, currency: .usd),
        WatchlistItem(symbol: "ETH-USD", displaySymbol: "ETH", name: "Ethereum", category: .crypto, currency: .usd),
        WatchlistItem(symbol: "SOL-USD", displaySymbol: "SOL", name: "Solana", category: .crypto, currency: .usd),
        WatchlistItem(symbol: "XRP-USD", displaySymbol: "XRP", name: "XRP", category: .crypto, currency: .usd),
        WatchlistItem(symbol: "AVAX-USD", displaySymbol: "AVAX", name: "Avalanche", category: .crypto, currency: .usd),

        // Döviz & Emtia
        WatchlistItem(symbol: "USDTRY=X", displaySymbol: "USD/TRY", name: "Amerikan Doları / TL", category: .forexCommodity, currency: .try),
        WatchlistItem(symbol: "EURTRY=X", displaySymbol: "EUR/TRY", name: "Euro / TL", category: .forexCommodity, currency: .try),
        WatchlistItem(symbol: "GRAM-ALTIN", displaySymbol: "GR.ALTIN", name: "Gram Altın (TL)", category: .forexCommodity, currency: .try),
        WatchlistItem(symbol: "GC=F", displaySymbol: "ONS ALTIN", name: "Altın Ons (USD)", category: .forexCommodity, currency: .usd),
        WatchlistItem(symbol: "SI=F", displaySymbol: "GÜMÜŞ", name: "Gümüş Ons (USD)", category: .forexCommodity, currency: .usd),
        WatchlistItem(symbol: "BZ=F", displaySymbol: "BRENT", name: "Brent Petrol (USD)", category: .forexCommodity, currency: .usd)
    ]

    public static let starterWatchlist: [WatchlistItem] = [
        WatchlistItem(symbol: "THYAO.IS", displaySymbol: "THYAO", name: "Türk Hava Yolları", category: .bist, currency: .try),
        WatchlistItem(symbol: "ASELS.IS", displaySymbol: "ASELS", name: "Aselsan", category: .bist, currency: .try),
        WatchlistItem(symbol: "XU100.IS", displaySymbol: "BIST100", name: "BIST 100 Endeksi", category: .bist, currency: .try),
        WatchlistItem(symbol: "AAPL", displaySymbol: "AAPL", name: "Apple Inc.", category: .us, currency: .usd),
        WatchlistItem(symbol: "NVDA", displaySymbol: "NVDA", name: "NVIDIA Corp.", category: .us, currency: .usd),
        WatchlistItem(symbol: "BTC-USD", displaySymbol: "BTC", name: "Bitcoin", category: .crypto, currency: .usd),
        WatchlistItem(symbol: "USDTRY=X", displaySymbol: "USD/TRY", name: "Amerikan Doları / TL", category: .forexCommodity, currency: .try),
        WatchlistItem(symbol: "GRAM-ALTIN", displaySymbol: "GR.ALTIN", name: "Gram Altın (TL)", category: .forexCommodity, currency: .try)
    ]

    /// Cross-market popular feed used in "Genel Popüler Hisseler" mode
    public static let featuredPopular: [WatchlistItem] = [
        WatchlistItem(symbol: "THYAO.IS", displaySymbol: "THYAO", name: "Türk Hava Yolları", category: .bist, currency: .try),
        WatchlistItem(symbol: "ASELS.IS", displaySymbol: "ASELS", name: "Aselsan", category: .bist, currency: .try),
        WatchlistItem(symbol: "GARAN.IS", displaySymbol: "GARAN", name: "Garanti BBVA", category: .bist, currency: .try),
        WatchlistItem(symbol: "XU100.IS", displaySymbol: "BIST100", name: "BIST 100 Endeksi", category: .bist, currency: .try),
        WatchlistItem(symbol: "AAPL", displaySymbol: "AAPL", name: "Apple Inc.", category: .us, currency: .usd),
        WatchlistItem(symbol: "NVDA", displaySymbol: "NVDA", name: "NVIDIA Corp.", category: .us, currency: .usd),
        WatchlistItem(symbol: "TSLA", displaySymbol: "TSLA", name: "Tesla Inc.", category: .us, currency: .usd),
        WatchlistItem(symbol: "MSFT", displaySymbol: "MSFT", name: "Microsoft Corp.", category: .us, currency: .usd),
        WatchlistItem(symbol: "BTC-USD", displaySymbol: "BTC", name: "Bitcoin", category: .crypto, currency: .usd),
        WatchlistItem(symbol: "ETH-USD", displaySymbol: "ETH", name: "Ethereum", category: .crypto, currency: .usd),
        WatchlistItem(symbol: "USDTRY=X", displaySymbol: "USD/TRY", name: "Amerikan Doları / TL", category: .forexCommodity, currency: .try),
        WatchlistItem(symbol: "GRAM-ALTIN", displaySymbol: "GR.ALTIN", name: "Gram Altın (TL)", category: .forexCommodity, currency: .try)
    ]

    public static let samplePortfolio: [PortfolioPosition] = [
        PortfolioPosition(
            symbol: "THYAO.IS",
            displaySymbol: "THYAO",
            name: "Türk Hava Yolları",
            category: .bist,
            quantity: 250,
            averageCost: 278.50,
            currency: .try,
            notes: "Örnek BIST pozisyonu"
        ),
        PortfolioPosition(
            symbol: "AAPL",
            displaySymbol: "AAPL",
            name: "Apple Inc.",
            category: .us,
            quantity: 12,
            averageCost: 210.00,
            currency: .usd,
            notes: "Örnek ABD pozisyonu"
        ),
        PortfolioPosition(
            symbol: "GRAM-ALTIN",
            displaySymbol: "GR.ALTIN",
            name: "Gram Altın (TL)",
            category: .forexCommodity,
            quantity: 15,
            averageCost: 2950.00,
            currency: .try,
            notes: "Örnek altın pozisyonu"
        )
    ]

    public static func cleanDisplaySymbol(for rawSymbol: String) -> String {
        if let found = all.first(where: { $0.symbol.caseInsensitiveCompare(rawSymbol) == .orderedSame }) {
            return found.displaySymbol
        }
        let upper = rawSymbol.uppercased()
        if upper.hasSuffix(".IS") {
            return String(upper.dropLast(3))
        }
        if upper.hasSuffix("-USD") {
            return String(upper.dropLast(4))
        }
        if upper.hasSuffix("=X") {
            let core = String(upper.dropLast(2))
            if core.count == 6 {
                return "\(core.prefix(3))/\(core.suffix(3))"
            }
            return core
        }
        return upper
    }

    public static func inferCategory(symbol: String, quoteType: String? = nil, exchange: String? = nil) -> MarketCategory {
        let upper = symbol.uppercased()
        let qt = (quoteType ?? "").uppercased()
        let ex = (exchange ?? "").uppercased()

        if upper == gramGoldSymbol || upper.hasSuffix("=X") || upper.hasSuffix("=F") || qt == "CURRENCY" || qt == "FUTURE" {
            return .forexCommodity
        }
        if upper.hasSuffix(".IS") || ex == "IST" {
            return .bist
        }
        if upper.hasSuffix("-USD") || upper.hasSuffix("-TRY") || qt == "CRYPTOCURRENCY" {
            return .crypto
        }
        return .us
    }

    public static func searchLocal(query: String) -> [SymbolSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else {
            return all.map {
                SymbolSearchResult(
                    symbol: $0.symbol,
                    displaySymbol: $0.displaySymbol,
                    name: $0.name,
                    category: $0.category,
                    currency: $0.currency,
                    exchange: $0.category.title
                )
            }
        }
        return all.compactMap { item in
            let matches = item.symbol.lowercased().contains(trimmed)
                || item.displaySymbol.lowercased().contains(trimmed)
                || item.name.lowercased().contains(trimmed)
                || item.category.title.lowercased().contains(trimmed)
            guard matches else { return nil }
            return SymbolSearchResult(
                symbol: item.symbol,
                displaySymbol: item.displaySymbol,
                name: item.name,
                category: item.category,
                currency: item.currency,
                exchange: item.category.title
            )
        }
    }
}

namespace InvestIsland.Core.Models;

public static class PopularSymbols
{
    public const string GramGoldSymbol = "GRAM-ALTIN";
    public const string UsdTrySymbol = "USDTRY=X";
    public const string EurTrySymbol = "EURTRY=X";
    public const string GoldOunceSymbol = "GC=F";
    public const double TroyOunceGrams = 31.1034768;

    public static readonly IReadOnlyList<WatchlistItem> All = new List<WatchlistItem>
    {
        // BIST
        new() { Symbol = "THYAO.IS", DisplaySymbol = "THYAO", Name = "Türk Hava Yolları", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "ASELS.IS", DisplaySymbol = "ASELS", Name = "Aselsan", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "GARAN.IS", DisplaySymbol = "GARAN", Name = "Garanti BBVA", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "BIMAS.IS", DisplaySymbol = "BIMAS", Name = "BİM Mağazalar", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "KCHOL.IS", DisplaySymbol = "KCHOL", Name = "Koç Holding", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "TUPRS.IS", DisplaySymbol = "TUPRS", Name = "Tüpraş", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "SISE.IS", DisplaySymbol = "SISE", Name = "Şişecam", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "EREGL.IS", DisplaySymbol = "EREGL", Name = "Erdemir", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "AKBNK.IS", DisplaySymbol = "AKBNK", Name = "Akbank", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "FROTO.IS", DisplaySymbol = "FROTO", Name = "Ford Otosan", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "XU100.IS", DisplaySymbol = "BIST100", Name = "BIST 100 Endeksi", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },

        // US
        new() { Symbol = "AAPL", DisplaySymbol = "AAPL", Name = "Apple Inc.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "NVDA", DisplaySymbol = "NVDA", Name = "NVIDIA Corp.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "MSFT", DisplaySymbol = "MSFT", Name = "Microsoft Corp.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "TSLA", DisplaySymbol = "TSLA", Name = "Tesla Inc.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "AMZN", DisplaySymbol = "AMZN", Name = "Amazon.com Inc.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "GOOGL", DisplaySymbol = "GOOGL", Name = "Alphabet Inc.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "META", DisplaySymbol = "META", Name = "Meta Platforms", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "^GSPC", DisplaySymbol = "S&P 500", Name = "S&P 500 Index", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "^IXIC", DisplaySymbol = "NASDAQ", Name = "NASDAQ Composite", Category = MarketCategory.Us, Currency = AssetCurrency.USD },

        // Crypto
        new() { Symbol = "BTC-USD", DisplaySymbol = "BTC", Name = "Bitcoin", Category = MarketCategory.Crypto, Currency = AssetCurrency.USD },
        new() { Symbol = "ETH-USD", DisplaySymbol = "ETH", Name = "Ethereum", Category = MarketCategory.Crypto, Currency = AssetCurrency.USD },
        new() { Symbol = "SOL-USD", DisplaySymbol = "SOL", Name = "Solana", Category = MarketCategory.Crypto, Currency = AssetCurrency.USD },
        new() { Symbol = "XRP-USD", DisplaySymbol = "XRP", Name = "XRP", Category = MarketCategory.Crypto, Currency = AssetCurrency.USD },
        new() { Symbol = "AVAX-USD", DisplaySymbol = "AVAX", Name = "Avalanche", Category = MarketCategory.Crypto, Currency = AssetCurrency.USD },

        // FX & Commodities
        new() { Symbol = "USDTRY=X", DisplaySymbol = "USD/TRY", Name = "US Dollar / TRY", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.TRY },
        new() { Symbol = "EURTRY=X", DisplaySymbol = "EUR/TRY", Name = "Euro / TRY", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.TRY },
        new() { Symbol = "GRAM-ALTIN", DisplaySymbol = "GR.ALTIN", Name = "Gram Altın (TL)", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.TRY },
        new() { Symbol = "GC=F", DisplaySymbol = "ONS ALTIN", Name = "Gold Ounce (USD)", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.USD },
        new() { Symbol = "SI=F", DisplaySymbol = "GÜMÜŞ", Name = "Silver Ounce (USD)", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.USD },
        new() { Symbol = "BZ=F", DisplaySymbol = "BRENT", Name = "Brent Crude Oil", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.USD }
    };

    public static List<WatchlistItem> CreateStarterWatchlist() => new()
    {
        new() { Symbol = "THYAO.IS", DisplaySymbol = "THYAO", Name = "Türk Hava Yolları", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "ASELS.IS", DisplaySymbol = "ASELS", Name = "Aselsan", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "XU100.IS", DisplaySymbol = "BIST100", Name = "BIST 100 Endeksi", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "AAPL", DisplaySymbol = "AAPL", Name = "Apple Inc.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "NVDA", DisplaySymbol = "NVDA", Name = "NVIDIA Corp.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "BTC-USD", DisplaySymbol = "BTC", Name = "Bitcoin", Category = MarketCategory.Crypto, Currency = AssetCurrency.USD },
        new() { Symbol = "USDTRY=X", DisplaySymbol = "USD/TRY", Name = "US Dollar / TRY", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.TRY },
        new() { Symbol = "GRAM-ALTIN", DisplaySymbol = "GR.ALTIN", Name = "Gram Altın (TL)", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.TRY }
    };

    public static IReadOnlyList<WatchlistItem> FeaturedPopular => new List<WatchlistItem>
    {
        new() { Symbol = "THYAO.IS", DisplaySymbol = "THYAO", Name = "Türk Hava Yolları", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "ASELS.IS", DisplaySymbol = "ASELS", Name = "Aselsan", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "GARAN.IS", DisplaySymbol = "GARAN", Name = "Garanti BBVA", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "XU100.IS", DisplaySymbol = "BIST100", Name = "BIST 100 Endeksi", Category = MarketCategory.Bist, Currency = AssetCurrency.TRY },
        new() { Symbol = "AAPL", DisplaySymbol = "AAPL", Name = "Apple Inc.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "NVDA", DisplaySymbol = "NVDA", Name = "NVIDIA Corp.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "TSLA", DisplaySymbol = "TSLA", Name = "Tesla Inc.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "MSFT", DisplaySymbol = "MSFT", Name = "Microsoft Corp.", Category = MarketCategory.Us, Currency = AssetCurrency.USD },
        new() { Symbol = "BTC-USD", DisplaySymbol = "BTC", Name = "Bitcoin", Category = MarketCategory.Crypto, Currency = AssetCurrency.USD },
        new() { Symbol = "ETH-USD", DisplaySymbol = "ETH", Name = "Ethereum", Category = MarketCategory.Crypto, Currency = AssetCurrency.USD },
        new() { Symbol = "USDTRY=X", DisplaySymbol = "USD/TRY", Name = "US Dollar / TRY", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.TRY },
        new() { Symbol = "GRAM-ALTIN", DisplaySymbol = "GR.ALTIN", Name = "Gram Altın (TL)", Category = MarketCategory.ForexCommodity, Currency = AssetCurrency.TRY }
    };

    public static string CleanDisplaySymbol(string rawSymbol)
    {
        var found = All.FirstOrDefault(x => x.Symbol.Equals(rawSymbol, StringComparison.OrdinalIgnoreCase));
        if (found is not null) return found.DisplaySymbol;

        var upper = rawSymbol.Trim().ToUpperInvariant();
        if (upper.EndsWith(".IS")) return upper[..^3];
        if (upper.EndsWith("-USD")) return upper[..^4];
        if (upper.EndsWith("=X"))
        {
            var core = upper[..^2];
            return core.Length == 6 ? $"{core[..3]}/{core[3..]}" : core;
        }
        return upper;
    }

    public static MarketCategory InferCategory(string symbol, string? quoteType = null, string? exchange = null)
    {
        var upper = symbol.Trim().ToUpperInvariant();
        var qt = (quoteType ?? "").ToUpperInvariant();
        var ex = (exchange ?? "").ToUpperInvariant();

        if (upper == GramGoldSymbol || upper.EndsWith("=X") || upper.EndsWith("=F") || qt is "CURRENCY" or "FUTURE")
            return MarketCategory.ForexCommodity;
        if (upper.EndsWith(".IS") || ex == "IST")
            return MarketCategory.Bist;
        if (upper.EndsWith("-USD") || upper.EndsWith("-TRY") || qt == "CRYPTOCURRENCY")
            return MarketCategory.Crypto;
        return MarketCategory.Us;
    }

    public static List<SymbolSearchResult> SearchLocal(string query)
    {
        var trimmed = (query ?? "").Trim().ToLowerInvariant();
        IEnumerable<WatchlistItem> source = string.IsNullOrEmpty(trimmed)
            ? All
            : All.Where(item =>
                item.Symbol.ToLowerInvariant().Contains(trimmed)
                || item.DisplaySymbol.ToLowerInvariant().Contains(trimmed)
                || item.Name.ToLowerInvariant().Contains(trimmed));

        return source.Select(item => new SymbolSearchResult
        {
            Symbol = item.Symbol,
            DisplaySymbol = item.DisplaySymbol,
            Name = item.Name,
            Category = item.Category,
            Currency = item.Currency,
            Exchange = item.Category.ToString()
        }).ToList();
    }
}

using System.Collections.Concurrent;
using System.Globalization;
using System.Net.Http.Headers;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Xml.Linq;
using InvestIsland.Core.Models;

namespace InvestIsland.Core.Services;

public sealed class MarketNewsService
{
    private static readonly CultureInfo TrCulture = CultureInfo.GetCultureInfo("tr-TR");

    /// <summary>
    /// Tier-1 central bank & macro shock catalysts (never generic daily filler like "borsa" or "dolar").
    /// </summary>
    private static readonly string[] MacroShockKeywords =
    {
        "faiz kararı", "faiz indirimi", "faiz artırımı", "politika faizi", "tcmb faiz",
        "merkez bankası faiz", "enflasyon verisi", "enflasyon açıklandı", "tüfe verisi",
        "kredi notu", "not artışı", "not indirimi", "fitch", "moody's", "devalüasyon",
        "devre kesici", "circuit breaker", "fed rate", "rate cut", "rate hike", "fomc",
        "cpi report", "inflation report", "interest rate decision", "tariff shock", "recession"
    };

    /// <summary>
    /// Strict high-impact corporate & market catalysts for asset moves & breaking news.
    /// </summary>
    private static readonly string[] HighImpactKeywords =
    {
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
    };

    private static readonly Dictionary<string, string[]> SymbolAliases = new(StringComparer.OrdinalIgnoreCase)
    {
        ["THYAO"] = new[] { "thyao", "türk hava yolları", "turk hava yollari", "thy" },
        ["ASELS"] = new[] { "asels", "aselsan" },
        ["GARAN"] = new[] { "garan", "garanti bbva", "garanti bankası" },
        ["AKBNK"] = new[] { "akbnk", "akbank" },
        ["ISCTR"] = new[] { "isctr", "iş bankası", "is bankasi" },
        ["YKBNK"] = new[] { "ykbnk", "yapı kredi", "yapi kredi" },
        ["KCHOL"] = new[] { "kchol", "koç holding", "koc holding" },
        ["SAHOL"] = new[] { "sahol", "sabancı holding", "sabanci holding" },
        ["TUPRS"] = new[] { "tuprs", "tüpraş", "tupras" },
        ["SISE"] = new[] { "sise", "şişecam", "sisecam" },
        ["BIMAS"] = new[] { "bimas", "bim birleşik" },
        ["EREGL"] = new[] { "eregl", "erdemir", "ereğli demir" },
        ["FROTO"] = new[] { "froto", "ford otosan" },
        ["TOASO"] = new[] { "toaso", "tofaş", "tofas" },
        ["SASA"] = new[] { "sasa polyester", "sasa" },
        ["HEKTS"] = new[] { "hekts", "hektaş", "hektas" },
        ["TCELL"] = new[] { "tcell", "turkcell" },
        ["XU100"] = new[] { "bist 100", "bist100", "xu100" },
        ["AAPL"] = new[] { "aapl", "apple" },
        ["NVDA"] = new[] { "nvda", "nvidia" },
        ["MSFT"] = new[] { "msft", "microsoft" },
        ["TSLA"] = new[] { "tsla", "tesla" },
        ["AMZN"] = new[] { "amzn", "amazon" },
        ["GOOGL"] = new[] { "googl", "alphabet", "google" },
        ["META"] = new[] { "meta platforms", "facebook", "meta" },
        ["AMD"] = new[] { "amd", "advanced micro" },
        ["BTC"] = new[] { "btc", "bitcoin" },
        ["ETH"] = new[] { "eth", "ethereum" },
        ["SOL"] = new[] { "solana" },
        ["XRP"] = new[] { "xrp", "ripple" },
        ["GR.ALTIN"] = new[] { "gram altın", "ons altın", "altın fiyatları", "altın rekor", "gold" },
        ["ALTIN"] = new[] { "ons altın", "gram altın", "altın fiyatları", "gold" },
        ["USD/TRY"] = new[] { "dolar/tl", "usd/try", "dolar kuru" },
        ["EUR/TRY"] = new[] { "euro/tl", "eur/try", "euro kuru" }
    };

    private static readonly HashSet<string> NameStopWords = new(StringComparer.OrdinalIgnoreCase)
    {
        "inc", "corp", "corporation", "holding", "a.ş", "a.s", "group", "limited", "ltd",
        "bank", "bankası", "trust", "etf", "usd", "try", "eur", "the", "and"
    };

    private readonly HttpClient _http;

    public MarketNewsService(HttpClient? httpClient = null)
    {
        if (httpClient is not null)
        {
            _http = httpClient;
        }
        else
        {
            _http = new HttpClient { Timeout = TimeSpan.FromSeconds(12) };
            _http.DefaultRequestHeaders.UserAgent.ParseAdd("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36");
            _http.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue("*/*"));
        }
    }

    public static bool IsHighImpactHeadline(string title)
    {
        var lower = (title ?? "").ToLower(TrCulture);
        return HighImpactKeywords.Any(k => ContainsPhraseOrWord(lower, k));
    }

    public static bool IsMacroShockHeadline(string title)
    {
        var lower = (title ?? "").ToLower(TrCulture);
        return MacroShockKeywords.Any(k => ContainsPhraseOrWord(lower, k));
    }

    public static HashSet<string> BuildPersonalizedTokens(
        IEnumerable<string> symbols,
        IEnumerable<string>? assetNames = null,
        string? customKeywords = null)
    {
        var tokens = new HashSet<string>(StringComparer.OrdinalIgnoreCase);

        foreach (var sym in symbols)
        {
            var clean = PopularSymbols.CleanDisplaySymbol(sym);
            if (clean.Length >= 3)
                tokens.Add(clean.ToLower(TrCulture));
            if (SymbolAliases.TryGetValue(clean, out var aliases))
            {
                foreach (var a in aliases) tokens.Add(a);
            }
        }

        if (assetNames is not null)
        {
            foreach (var name in assetNames)
            {
                var lower = (name ?? "").Trim().ToLower(TrCulture);
                if (lower.Length >= 4) tokens.Add(lower);
                foreach (var word in Regex.Split(lower, @"[^\p{L}\p{Nd}]+"))
                {
                    if (word.Length >= 4 && !NameStopWords.Contains(word))
                        tokens.Add(word);
                }
            }
        }

        if (!string.IsNullOrWhiteSpace(customKeywords))
        {
            foreach (var part in customKeywords.Split(new[] { ',', ';', '\n', '\r' }, StringSplitOptions.RemoveEmptyEntries))
            {
                var trimmed = part.Trim().ToLower(TrCulture);
                if (trimmed.Length >= 2) tokens.Add(trimmed);
            }
        }

        return tokens;
    }

    public static bool MatchesPersonalizedTokens(MarketNewsItem item, HashSet<string> tokens)
    {
        if (tokens.Count == 0) return false;
        if (!string.IsNullOrEmpty(item.RelatedSymbol) && tokens.Contains(item.RelatedSymbol.ToLower(TrCulture)))
            return true;
        var titleLower = (item.Title ?? "").ToLower(TrCulture);
        return tokens.Any(t => ContainsPhraseOrWord(titleLower, t));
    }

    /// <summary>
    /// Strict live notification gate: fresh (&lt;= 45 min) + personally relevant or tier-1 critical only.
    /// </summary>
    public static bool ShouldNotify(MarketNewsItem item, NewsScope scope, DateTime? nowUtc = null)
    {
        var now = nowUtc ?? DateTime.UtcNow;
        if ((now - item.PublishedAt.ToUniversalTime()).TotalMinutes > 45)
            return false;

        return scope switch
        {
            NewsScope.MyAssets => item.IsPersonalizedMatch && (item.IsImportant || !string.IsNullOrEmpty(item.RelatedSymbol)),
            NewsScope.MyAssetsAndMacro => item.IsPersonalizedMatch
                ? (item.IsImportant || !string.IsNullOrEmpty(item.RelatedSymbol))
                : IsMacroShockHeadline(item.Title),
            _ => item.IsImportant
        };
    }

    private static bool ContainsPhraseOrWord(string text, string term)
    {
        if (string.IsNullOrEmpty(term)) return false;
        if (term.Contains(' ') || term.Contains('/') || term.Contains('-') || term.Contains(':'))
            return text.Contains(term, StringComparison.Ordinal);
        if (term.Length <= 4)
            return Regex.IsMatch(text, $@"(?<!\p{{L}}){Regex.Escape(term)}(?!\p{{L}})", RegexOptions.CultureInvariant);
        return text.Contains(term, StringComparison.Ordinal);
    }

    public async Task<List<MarketNewsItem>> FetchNewsAsync(
        IEnumerable<string> symbols,
        NewsScope scope,
        IEnumerable<NewsSource> sources,
        IEnumerable<string>? assetNames = null,
        string? customKeywords = null,
        CancellationToken ct = default)
    {
        var activeSources = sources.Distinct().ToList();
        if (activeSources.Count == 0)
            activeSources.AddRange(new[] { NewsSource.BloombergHT, NewsSource.InvestingTR, NewsSource.YahooFinance });

        var symbolList = symbols.Where(s => !s.Equals(PopularSymbols.GramGoldSymbol, StringComparison.OrdinalIgnoreCase)).ToList();
        var bag = new ConcurrentBag<MarketNewsItem>();

        var tasks = new List<Task>();
        foreach (var src in activeSources)
        {
            if (src == NewsSource.YahooFinance)
            {
                var queries = scope is NewsScope.MyAssets or NewsScope.MyAssetsAndMacro
                    ? symbolList.Take(6).DefaultIfEmpty("AAPL").ToList()
                    : new[] { "BIST", "AAPL", "NVDA", "BTC-USD", "GC=F", "Federal Reserve" }
                        .Concat(symbolList.Take(3)).Distinct().ToList();

                foreach (var q in queries)
                {
                    tasks.Add(Task.Run(async () =>
                    {
                        try
                        {
                            var url = $"https://query1.finance.yahoo.com/v1/finance/search?q={Uri.EscapeDataString(q)}&quotesCount=0&newsCount=5";
                            var json = await _http.GetStringAsync(url, ct);
                            foreach (var item in ParseYahooNewsJson(json, q)) bag.Add(item);
                        }
                        catch { }
                    }, ct));
                }
            }
            else if (src.RssUrl() is string rssUrl)
            {
                tasks.Add(Task.Run(async () =>
                {
                    try
                    {
                        var xml = await _http.GetStringAsync(rssUrl, ct);
                        foreach (var item in ParseRssFeed(xml, src.Title())) bag.Add(item);
                    }
                    catch { }
                }, ct));
            }
        }

        await Task.WhenAll(tasks);

        var personalTokens = BuildPersonalizedTokens(symbols, assetNames, customKeywords);
        var annotated = bag.ToList();
        foreach (var item in annotated)
            item.IsPersonalizedMatch = MatchesPersonalizedTokens(item, personalTokens);

        IEnumerable<MarketNewsItem> filtered = scope switch
        {
            NewsScope.MyAssets => annotated.Where(i => i.IsPersonalizedMatch).ToList() is { Count: > 0 } myList
                ? myList
                : annotated.Where(i => i.IsImportant),
            NewsScope.MyAssetsAndMacro => annotated.Where(i => i.IsPersonalizedMatch || IsMacroShockHeadline(i.Title)).ToList() is { Count: > 0 } combined
                ? combined
                : annotated,
            _ => annotated
        };

        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        return filtered
            .OrderByDescending(i => i.PublishedAt)
            .Where(i => seen.Add(i.Title.Trim()))
            .Take(30)
            .ToList();
    }

    public static List<MarketNewsItem> ParseYahooNewsJson(string json, string? fallbackSymbol = null)
    {
        var items = new List<MarketNewsItem>();
        using var doc = JsonDocument.Parse(json);
        if (!doc.RootElement.TryGetProperty("news", out var newsArr) || newsArr.ValueKind != JsonValueKind.Array)
            return items;

        foreach (var raw in newsArr.EnumerateArray())
        {
            var title = raw.TryGetProperty("title", out var t) ? t.GetString() : null;
            var link = raw.TryGetProperty("link", out var l) ? l.GetString() : null;
            if (string.IsNullOrWhiteSpace(title) || string.IsNullOrWhiteSpace(link)) continue;

            var id = (raw.TryGetProperty("uuid", out var u) ? u.GetString() : null) ?? link;
            var pub = (raw.TryGetProperty("publisher", out var p) ? p.GetString() : null) ?? "Yahoo Finance";
            var date = raw.TryGetProperty("providerPublishTime", out var ts) && ts.TryGetInt64(out var unix)
                ? DateTimeOffset.FromUnixTimeSeconds(unix).UtcDateTime
                : DateTime.UtcNow;

            string? sym = fallbackSymbol;
            if (raw.TryGetProperty("relatedTickers", out var rt) && rt.ValueKind == JsonValueKind.Array && rt.GetArrayLength() > 0)
                sym = rt[0].GetString() ?? fallbackSymbol;

            items.Add(new MarketNewsItem
            {
                Id = id,
                Title = title.Trim(),
                Publisher = pub,
                Link = link.Trim(),
                PublishedAt = date,
                RelatedSymbol = string.IsNullOrWhiteSpace(sym) ? null : PopularSymbols.CleanDisplaySymbol(sym),
                IsImportant = IsHighImpactHeadline(title)
            });
        }

        return items;
    }

    public static List<MarketNewsItem> ParseRssFeed(string xmlContent, string publisherName)
    {
        var results = new List<MarketNewsItem>();
        try
        {
            var doc = XDocument.Parse(xmlContent);
            var nodes = doc.Descendants().Where(e =>
                e.Name.LocalName.Equals("item", StringComparison.OrdinalIgnoreCase)
                || e.Name.LocalName.Equals("entry", StringComparison.OrdinalIgnoreCase));

            foreach (var node in nodes)
            {
                var rawTitle = node.Elements().FirstOrDefault(e => e.Name.LocalName.Equals("title", StringComparison.OrdinalIgnoreCase))?.Value ?? "";
                var title = Regex.Replace(rawTitle, "<[^>]+>", "").Trim();

                var linkEl = node.Elements().FirstOrDefault(e => e.Name.LocalName.Equals("link", StringComparison.OrdinalIgnoreCase));
                var link = linkEl?.Attribute("href")?.Value ?? linkEl?.Value ?? "";
                link = link.Trim();

                if (string.IsNullOrWhiteSpace(title) || string.IsNullOrWhiteSpace(link)) continue;

                var guid = node.Elements().FirstOrDefault(e =>
                    e.Name.LocalName.Equals("guid", StringComparison.OrdinalIgnoreCase)
                    || e.Name.LocalName.Equals("id", StringComparison.OrdinalIgnoreCase))?.Value?.Trim();

                var pubStr = node.Elements().FirstOrDefault(e =>
                    e.Name.LocalName.Equals("pubDate", StringComparison.OrdinalIgnoreCase)
                    || e.Name.LocalName.Equals("published", StringComparison.OrdinalIgnoreCase)
                    || e.Name.LocalName.Equals("updated", StringComparison.OrdinalIgnoreCase))?.Value?.Trim();

                var published = DateTime.UtcNow;
                if (!string.IsNullOrWhiteSpace(pubStr)
                    && DateTimeOffset.TryParse(pubStr, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out var dto))
                {
                    published = dto.UtcDateTime;
                }

                results.Add(new MarketNewsItem
                {
                    Id = string.IsNullOrWhiteSpace(guid) ? link : guid,
                    Title = title,
                    Publisher = publisherName,
                    Link = link,
                    PublishedAt = published,
                    RelatedSymbol = null,
                    IsImportant = IsHighImpactHeadline(title)
                });
            }
        }
        catch
        {
            // Malformed feed gracefully ignored
        }
        return results;
    }
}

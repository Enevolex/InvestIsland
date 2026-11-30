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
    private static readonly string[] HighImpactKeywords =
    {
        "fed", "fomc", "inflation", "enflasyon", "faiz", "tcmb", "rate", "cut", "hike",
        "earnings", "bilanço", "temettü", "dividend", "merger", "acquisition", "sec",
        "etf", "rally", "plunge", "surge", "crash", "record", "rekora", "rekor", "tariffs",
        "gdp", "cpi", "ppi", "jobs", "gold", "altın", "bitcoin", "breaking", "son dakika",
        "bist", "dolar", "merkez bankası", "ekonomi", "borsa", "yükseliş", "düşüş"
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
        var lower = (title ?? "").ToLowerInvariant();
        return HighImpactKeywords.Any(k => lower.Contains(k, StringComparison.Ordinal));
    }

    public async Task<List<MarketNewsItem>> FetchNewsAsync(
        IEnumerable<string> symbols,
        NewsScope scope,
        IEnumerable<NewsSource> sources,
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
                var queries = scope == NewsScope.MyAssets
                    ? symbolList.Take(5).DefaultIfEmpty("AAPL").ToList()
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

        IEnumerable<MarketNewsItem> filtered = bag;
        if (scope == NewsScope.MyAssets && symbolList.Count > 0)
        {
            var tokens = symbolList.Select(s => PopularSymbols.CleanDisplaySymbol(s).ToLowerInvariant()).Where(t => t.Length >= 3).ToHashSet();
            var matching = bag.Where(item =>
                (!string.IsNullOrEmpty(item.RelatedSymbol) && tokens.Contains(item.RelatedSymbol.ToLowerInvariant()))
                || tokens.Any(t => item.Title.ToLowerInvariant().Contains(t))).ToList();
            if (matching.Count > 0) filtered = matching;
        }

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

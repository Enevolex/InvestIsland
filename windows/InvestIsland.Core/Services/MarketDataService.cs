using System.Collections.Concurrent;
using System.Globalization;
using System.Net.Http.Headers;
using System.Text.Json;
using InvestIsland.Core.Models;

namespace InvestIsland.Core.Services;

public sealed class MarketDataService
{
    private static readonly string[] YahooHosts = { "query1.finance.yahoo.com", "query2.finance.yahoo.com" };
    private readonly HttpClient _http;

    public MarketDataService(HttpClient? httpClient = null)
    {
        if (httpClient is not null)
        {
            _http = httpClient;
        }
        else
        {
            _http = new HttpClient { Timeout = TimeSpan.FromSeconds(12) };
            _http.DefaultRequestHeaders.UserAgent.ParseAdd("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36");
            _http.DefaultRequestHeaders.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        }
    }

    public async Task<Dictionary<string, MarketQuote>> FetchQuotesAsync(
        IEnumerable<string> symbols,
        MarketDataProvider provider = MarketDataProvider.YahooFree,
        string apiKey = "",
        CancellationToken ct = default)
    {
        var fetchSet = new HashSet<string>(symbols, StringComparer.OrdinalIgnoreCase);
        bool needsGramGold = fetchSet.Remove(PopularSymbols.GramGoldSymbol);
        fetchSet.Add(PopularSymbols.UsdTrySymbol);
        fetchSet.Add(PopularSymbols.EurTrySymbol);
        if (needsGramGold) fetchSet.Add(PopularSymbols.GoldOunceSymbol);

        var trimmedKey = (apiKey ?? "").Trim();
        var activeProvider = (provider != MarketDataProvider.YahooFree && !string.IsNullOrEmpty(trimmedKey))
            ? provider
            : MarketDataProvider.YahooFree;

        var results = new ConcurrentDictionary<string, MarketQuote>(StringComparer.OrdinalIgnoreCase);

        await Parallel.ForEachAsync(fetchSet, new ParallelOptions { MaxDegreeOfParallelism = 6, CancellationToken = ct }, async (symbol, token) =>
        {
            var quote = await FetchSingleQuoteAsync(symbol, activeProvider, trimmedKey, token);
            if (quote is not null) results[symbol] = quote;
        });

        var dict = new Dictionary<string, MarketQuote>(results, StringComparer.OrdinalIgnoreCase);

        if (needsGramGold
            && dict.TryGetValue(PopularSymbols.GoldOunceSymbol, out var goldOunce)
            && dict.TryGetValue(PopularSymbols.UsdTrySymbol, out var usdTry))
        {
            dict[PopularSymbols.GramGoldSymbol] = ComputeGramGoldQuote(goldOunce, usdTry);
        }

        return dict;
    }

    private async Task<MarketQuote?> FetchSingleQuoteAsync(string symbol, MarketDataProvider provider, string apiKey, CancellationToken ct)
    {
        MarketQuote? yahooBaseline = null;
        try { yahooBaseline = await FetchYahooChartQuoteAsync(symbol, ChartRange.Day, ct); } catch { }

        if (provider == MarketDataProvider.YahooFree)
            return yahooBaseline;

        try
        {
            var spark = yahooBaseline?.Sparkline ?? new List<double>();
            var live = provider switch
            {
                MarketDataProvider.TwelveData => await FetchTwelveDataQuoteAsync(symbol, apiKey, spark, ct),
                MarketDataProvider.Finnhub => await FetchFinnhubQuoteAsync(symbol, apiKey, spark, ct),
                MarketDataProvider.AlphaVantage => await FetchAlphaVantageQuoteAsync(symbol, apiKey, spark, ct),
                _ => null
            };
            return live ?? yahooBaseline;
        }
        catch
        {
            return yahooBaseline;
        }
    }

    public async Task<(bool Success, string Message)> TestApiConnectionAsync(MarketDataProvider provider, string apiKey, ResolvedLanguage lang)
    {
        var key = (apiKey ?? "").Trim();
        if (provider == MarketDataProvider.YahooFree)
        {
            try
            {
                var q = await FetchYahooChartQuoteAsync("AAPL", ChartRange.Day, CancellationToken.None);
                return (true, lang.T($"Yahoo Finance aktif (AAPL: ${q.Price:0.00} · Gecikmeli)", $"Yahoo Finance active (AAPL: ${q.Price:0.00} · Delayed)"));
            }
            catch (Exception ex)
            {
                return (false, ex.Message);
            }
        }

        if (string.IsNullOrEmpty(key))
            return (false, lang.T("Lütfen geçerli bir API anahtarı girin.", "Please enter a valid API key."));

        try
        {
            MarketQuote? q = provider switch
            {
                MarketDataProvider.TwelveData => await FetchTwelveDataQuoteAsync("AAPL", key, new(), CancellationToken.None),
                MarketDataProvider.Finnhub => await FetchFinnhubQuoteAsync("AAPL", key, new(), CancellationToken.None),
                MarketDataProvider.AlphaVantage => await FetchAlphaVantageQuoteAsync("AAPL", key, new(), CancellationToken.None),
                _ => null
            };
            if (q is null || q.Price <= 0)
                return (false, lang.T("API yanıtında geçerli fiyat bulunamadı.", "API did not return a valid quote."));

            return (true, lang.T($"{provider.ShortBadge(lang)} doğrulandı! AAPL: ${q.Price:0.00}", $"{provider.ShortBadge(lang)} verified! AAPL: ${q.Price:0.00}"));
        }
        catch (Exception ex)
        {
            return (false, lang.T($"Doğrulama başarısız: {ex.Message}", $"Verification failed: {ex.Message}"));
        }
    }

    public static string MapSymbolForTwelveData(string yahooSymbol)
    {
        var upper = yahooSymbol.Trim().ToUpperInvariant();
        if (upper.EndsWith(".IS")) return $"{upper[..^3]}:BIST";
        if (upper.EndsWith("-USD")) return $"{upper[..^4]}/USD";
        if (upper.EndsWith("=X"))
        {
            var core = upper[..^2];
            if (core.Length == 6) return $"{core[..3]}/{core[3..]}";
        }
        return upper;
    }

    public static string? MapSymbolForFinnhub(string yahooSymbol)
    {
        var upper = yahooSymbol.Trim().ToUpperInvariant();
        if (upper.EndsWith(".IS") || upper.StartsWith("^") || upper.EndsWith("=F") || upper.EndsWith("=X"))
            return null;
        if (upper.EndsWith("-USD")) return $"BINANCE:{upper[..^4]}USDT";
        return upper;
    }

    private async Task<MarketQuote?> FetchTwelveDataQuoteAsync(string symbol, string apiKey, List<double> fallbackSparkline, CancellationToken ct)
    {
        var mapped = Uri.EscapeDataString(MapSymbolForTwelveData(symbol));
        var url = $"https://api.twelvedata.com/quote?symbol={mapped}&apikey={Uri.EscapeDataString(apiKey)}";
        using var resp = await _http.GetAsync(url, ct);
        resp.EnsureSuccessStatusCode();
        var json = await resp.Content.ReadAsStringAsync(ct);
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;

        if (root.TryGetProperty("status", out var statusEl) && statusEl.GetString()?.Equals("error", StringComparison.OrdinalIgnoreCase) == true)
        {
            var msg = root.TryGetProperty("message", out var m) ? m.GetString() : "Twelve Data error";
            throw new InvalidOperationException(msg);
        }

        if (!TryParseDoubleProp(root, "close", out var price) || price <= 0) return null;
        var prev = TryParseDoubleProp(root, "previous_close", out var p) && p > 0 ? p : price;
        double? high = TryParseDoubleProp(root, "high", out var h) ? h : null;
        double? low = TryParseDoubleProp(root, "low", out var l) ? l : null;
        var curr = root.TryGetProperty("currency", out var curEl)
            ? EnumDisplayExtensions.ParseCurrency(curEl.GetString())
            : (symbol.EndsWith(".IS", StringComparison.OrdinalIgnoreCase) ? AssetCurrency.TRY : AssetCurrency.USD);

        var spark = new List<double>(fallbackSparkline);
        if (spark.Count > 0) spark[^1] = price; else spark.AddRange(new[] { prev, price });

        return new MarketQuote
        {
            Symbol = symbol,
            Price = price,
            PreviousClose = prev,
            DayHigh = high,
            DayLow = low,
            Currency = curr,
            MarketState = "REGULAR",
            Sparkline = spark,
            IsDelayed = false,
            ProviderName = "Twelve Data",
            UpdatedAt = DateTime.UtcNow
        };
    }

    private async Task<MarketQuote?> FetchFinnhubQuoteAsync(string symbol, string apiKey, List<double> fallbackSparkline, CancellationToken ct)
    {
        var mapped = MapSymbolForFinnhub(symbol);
        if (mapped is null) return null;

        var url = $"https://finnhub.io/api/v1/quote?symbol={Uri.EscapeDataString(mapped)}&token={Uri.EscapeDataString(apiKey)}";
        using var resp = await _http.GetAsync(url, ct);
        if (resp.StatusCode is System.Net.HttpStatusCode.Unauthorized or System.Net.HttpStatusCode.Forbidden)
            throw new InvalidOperationException("Invalid Finnhub API key.");
        resp.EnsureSuccessStatusCode();

        var json = await resp.Content.ReadAsStringAsync(ct);
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;
        if (!TryParseDoubleProp(root, "c", out var price) || price <= 0) return null;
        var prev = TryParseDoubleProp(root, "pc", out var pc) && pc > 0 ? pc : price;
        double? high = TryParseDoubleProp(root, "h", out var h) ? h : null;
        double? low = TryParseDoubleProp(root, "l", out var l) ? l : null;

        var spark = new List<double>(fallbackSparkline);
        if (spark.Count > 0) spark[^1] = price; else spark.AddRange(new[] { prev, price });

        return new MarketQuote
        {
            Symbol = symbol,
            Price = price,
            PreviousClose = prev,
            DayHigh = high,
            DayLow = low,
            Currency = AssetCurrency.USD,
            MarketState = "REGULAR",
            Sparkline = spark,
            IsDelayed = false,
            ProviderName = "Finnhub",
            UpdatedAt = DateTime.UtcNow
        };
    }

    private async Task<MarketQuote?> FetchAlphaVantageQuoteAsync(string symbol, string apiKey, List<double> fallbackSparkline, CancellationToken ct)
    {
        var upper = symbol.Trim().ToUpperInvariant();
        if (upper.StartsWith("^") || upper.EndsWith("=F") || upper.EndsWith("=X") || upper.EndsWith("-USD"))
            return null;

        var url = $"https://www.alphavantage.co/query?function=GLOBAL_QUOTE&symbol={Uri.EscapeDataString(upper)}&apikey={Uri.EscapeDataString(apiKey)}";
        using var resp = await _http.GetAsync(url, ct);
        resp.EnsureSuccessStatusCode();
        var json = await resp.Content.ReadAsStringAsync(ct);
        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;

        if (root.TryGetProperty("Error Message", out var err)) throw new InvalidOperationException(err.GetString());
        if (root.TryGetProperty("Information", out var info)) throw new InvalidOperationException(info.GetString());
        if (!root.TryGetProperty("Global Quote", out var gq)) return null;

        if (!TryParseDoubleProp(gq, "05. price", out var price) || price <= 0) return null;
        var prev = TryParseDoubleProp(gq, "08. previous close", out var pc) && pc > 0 ? pc : price;
        double? high = TryParseDoubleProp(gq, "03. high", out var h) ? h : null;
        double? low = TryParseDoubleProp(gq, "04. low", out var l) ? l : null;

        var spark = new List<double>(fallbackSparkline);
        if (spark.Count > 0) spark[^1] = price; else spark.AddRange(new[] { prev, price });

        return new MarketQuote
        {
            Symbol = symbol,
            Price = price,
            PreviousClose = prev,
            DayHigh = high,
            DayLow = low,
            Currency = upper.EndsWith(".IS") ? AssetCurrency.TRY : AssetCurrency.USD,
            MarketState = "REGULAR",
            Sparkline = spark,
            IsDelayed = false,
            ProviderName = "Alpha Vantage",
            UpdatedAt = DateTime.UtcNow
        };
    }

    public async Task<List<double>> FetchSparklineAsync(string symbol, ChartRange range, CancellationToken ct = default)
    {
        if (symbol.Equals(PopularSymbols.GramGoldSymbol, StringComparison.OrdinalIgnoreCase))
        {
            var goldTask = FetchYahooChartQuoteAsync(PopularSymbols.GoldOunceSymbol, range, ct);
            var fxTask = FetchYahooChartQuoteAsync(PopularSymbols.UsdTrySymbol, range, ct);
            await Task.WhenAll(goldTask, fxTask);
            return ComputeGramGoldQuote(goldTask.Result, fxTask.Result).Sparkline;
        }
        var q = await FetchYahooChartQuoteAsync(symbol, range, ct);
        return q.Sparkline;
    }

    public async Task<MarketQuote> FetchYahooChartQuoteAsync(string symbol, ChartRange range, CancellationToken ct)
    {
        var (rangeStr, intervalStr) = range.YahooParams();
        var encoded = Uri.EscapeDataString(symbol);
        Exception? lastErr = null;

        foreach (var host in YahooHosts)
        {
            try
            {
                var url = $"https://{host}/v8/finance/chart/{encoded}?interval={intervalStr}&range={rangeStr}&includePrePost=false";
                using var resp = await _http.GetAsync(url, ct);
                resp.EnsureSuccessStatusCode();
                var json = await resp.Content.ReadAsStringAsync(ct);
                return ParseYahooChartJson(json, symbol);
            }
            catch (Exception ex)
            {
                lastErr = ex;
            }
        }
        throw lastErr ?? new InvalidOperationException("No market data.");
    }

    public static MarketQuote ParseYahooChartJson(string json, string requestedSymbol)
    {
        using var doc = JsonDocument.Parse(json);
        var results = doc.RootElement.GetProperty("chart").GetProperty("result");
        if (results.ValueKind != JsonValueKind.Array || results.GetArrayLength() == 0)
            throw new InvalidOperationException("No chart result.");

        var first = results[0];
        var meta = first.GetProperty("meta");

        var closes = new List<double>();
        if (first.TryGetProperty("indicators", out var ind)
            && ind.TryGetProperty("quote", out var qArr)
            && qArr.ValueKind == JsonValueKind.Array
            && qArr.GetArrayLength() > 0
            && qArr[0].TryGetProperty("close", out var closeArr)
            && closeArr.ValueKind == JsonValueKind.Array)
        {
            foreach (var item in closeArr.EnumerateArray())
            {
                if (item.ValueKind == JsonValueKind.Number && item.TryGetDouble(out var v))
                    closes.Add(v);
            }
        }

        double price = TryParseDoubleProp(meta, "regularMarketPrice", out var rmp) ? rmp : (closes.Count > 0 ? closes[^1] : 0);
        if (price <= 0) throw new InvalidOperationException("Invalid price.");

        double prevClose = TryParseDoubleProp(meta, "chartPreviousClose", out var cpc) ? cpc
            : (TryParseDoubleProp(meta, "previousClose", out var pc) ? pc : (closes.Count > 0 ? closes[0] : price));

        double? dayHigh = TryParseDoubleProp(meta, "regularMarketDayHigh", out var dh) ? dh : (closes.Count > 0 ? closes.Max() : null);
        double? dayLow = TryParseDoubleProp(meta, "regularMarketDayLow", out var dl) ? dl : (closes.Count > 0 ? closes.Min() : null);
        var currency = meta.TryGetProperty("currency", out var cur) ? EnumDisplayExtensions.ParseCurrency(cur.GetString()) : AssetCurrency.USD;
        var marketState = meta.TryGetProperty("marketState", out var ms) ? (ms.GetString() ?? "REGULAR") : "REGULAR";

        var spark = Downsample(closes.Count >= 2 ? closes : new List<double> { prevClose, price }, 36);

        return new MarketQuote
        {
            Symbol = requestedSymbol,
            Price = price,
            PreviousClose = prevClose,
            DayHigh = dayHigh,
            DayLow = dayLow,
            Currency = currency,
            MarketState = marketState,
            Sparkline = spark,
            IsDelayed = true,
            ProviderName = "Yahoo Finance",
            UpdatedAt = DateTime.UtcNow
        };
    }

    public static MarketQuote ComputeGramGoldQuote(MarketQuote goldOunce, MarketQuote usdTry)
    {
        var gramPrice = (goldOunce.Price * usdTry.Price) / PopularSymbols.TroyOunceGrams;
        var gramPrev = (goldOunce.PreviousClose * usdTry.PreviousClose) / PopularSymbols.TroyOunceGrams;

        var spark = new List<double>();
        if (goldOunce.Sparkline.Count > 0 && usdTry.Sparkline.Count > 0)
        {
            int count = Math.Min(goldOunce.Sparkline.Count, usdTry.Sparkline.Count);
            var gPts = Downsample(goldOunce.Sparkline, count);
            var fPts = Downsample(usdTry.Sparkline, count);
            for (int i = 0; i < Math.Min(gPts.Count, fPts.Count); i++)
                spark.Add((gPts[i] * fPts[i]) / PopularSymbols.TroyOunceGrams);
        }
        else
        {
            spark.AddRange(new[] { gramPrev, gramPrice });
        }

        return new MarketQuote
        {
            Symbol = PopularSymbols.GramGoldSymbol,
            Price = gramPrice,
            PreviousClose = gramPrev,
            DayHigh = spark.Count > 0 ? spark.Max() : gramPrice,
            DayLow = spark.Count > 0 ? spark.Min() : gramPrice,
            Currency = AssetCurrency.TRY,
            MarketState = goldOunce.MarketState,
            Sparkline = spark,
            IsDelayed = goldOunce.IsDelayed || usdTry.IsDelayed,
            ProviderName = goldOunce.ProviderName,
            UpdatedAt = goldOunce.UpdatedAt > usdTry.UpdatedAt ? goldOunce.UpdatedAt : usdTry.UpdatedAt
        };
    }

    public async Task<List<SymbolSearchResult>> SearchSymbolsAsync(string query, CancellationToken ct = default)
    {
        var local = PopularSymbols.SearchLocal(query);
        var trimmed = (query ?? "").Trim();
        if (trimmed.Length < 2) return local;

        try
        {
            var url = $"https://query1.finance.yahoo.com/v1/finance/search?q={Uri.EscapeDataString(trimmed)}&quotesCount=12&newsCount=0";
            using var resp = await _http.GetAsync(url, ct);
            if (!resp.IsSuccessStatusCode) return local;
            var json = await resp.Content.ReadAsStringAsync(ct);
            using var doc = JsonDocument.Parse(json);

            var merged = new List<SymbolSearchResult>(local);
            var seen = new HashSet<string>(local.Select(x => x.Symbol), StringComparer.OrdinalIgnoreCase);

            if (doc.RootElement.TryGetProperty("quotes", out var quotesArr) && quotesArr.ValueKind == JsonValueKind.Array)
            {
                foreach (var item in quotesArr.EnumerateArray())
                {
                    if (!item.TryGetProperty("symbol", out var symEl)) continue;
                    var sym = symEl.GetString();
                    if (string.IsNullOrWhiteSpace(sym) || !seen.Add(sym)) continue;

                    var qType = item.TryGetProperty("quoteType", out var qt) ? qt.GetString() : null;
                    var exch = item.TryGetProperty("exchange", out var ex) ? ex.GetString() : null;
                    var cat = PopularSymbols.InferCategory(sym, qType, exch);
                    var curr = cat == MarketCategory.Bist || sym.Contains("TRY", StringComparison.OrdinalIgnoreCase)
                        ? AssetCurrency.TRY : AssetCurrency.USD;
                    var name = (item.TryGetProperty("shortname", out var sn) ? sn.GetString() : null)
                        ?? (item.TryGetProperty("longname", out var ln) ? ln.GetString() : null)
                        ?? sym;

                    merged.Add(new SymbolSearchResult
                    {
                        Symbol = sym,
                        DisplaySymbol = PopularSymbols.CleanDisplaySymbol(sym),
                        Name = name,
                        Category = cat,
                        Currency = curr,
                        Exchange = exch ?? cat.ToString()
                    });
                }
            }
            return merged;
        }
        catch
        {
            return local;
        }
    }

    public static List<double> Downsample(List<double> points, int maxPoints)
    {
        if (points.Count <= maxPoints || maxPoints < 2) return new List<double>(points);
        var output = new List<double>(maxPoints);
        double step = (double)(points.Count - 1) / (maxPoints - 1);
        for (int i = 0; i < maxPoints; i++)
        {
            int idx = Math.Min((int)Math.Round(i * step), points.Count - 1);
            output.Add(points[idx]);
        }
        return output;
    }

    private static bool TryParseDoubleProp(JsonElement el, string prop, out double value)
    {
        value = 0;
        if (!el.TryGetProperty(prop, out var child)) return false;
        if (child.ValueKind == JsonValueKind.Number) return child.TryGetDouble(out value);
        if (child.ValueKind == JsonValueKind.String)
            return double.TryParse(child.GetString(), NumberStyles.Float, CultureInfo.InvariantCulture, out value);
        return false;
    }
}

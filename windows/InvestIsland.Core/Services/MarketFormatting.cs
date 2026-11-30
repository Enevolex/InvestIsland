using System.Globalization;
using InvestIsland.Core.Models;

namespace InvestIsland.Core.Services;

public static class MarketFormatting
{
    private static readonly CultureInfo TrCulture = new("tr-TR");
    private static readonly CultureInfo EnCulture = new("en-US");

    private static CultureInfo CultureFor(ResolvedLanguage lang) =>
        lang == ResolvedLanguage.Turkish ? TrCulture : EnCulture;

    public static string FormatPrice(double value, AssetCurrency currency, bool compact = false, ResolvedLanguage lang = ResolvedLanguage.Turkish)
    {
        var abs = Math.Abs(value);
        var sign = value < 0 ? "-" : "";
        var culture = CultureFor(lang);
        var sym = currency.Symbol();

        if (compact)
        {
            if (abs >= 1_000_000_000)
                return $"{sign}{sym}{(abs / 1_000_000_000).ToString("0.##", culture)}{(lang == ResolvedLanguage.Turkish ? "Mr" : "B")}";
            if (abs >= 1_000_000)
                return $"{sign}{sym}{(abs / 1_000_000).ToString("0.##", culture)}M";
            if (abs >= 100_000)
                return $"{sign}{sym}{(abs / 1_000).ToString("0.#", culture)}{(lang == ResolvedLanguage.Turkish ? "B" : "K")}";
        }

        string fmt = abs >= 1000
            ? (compact ? "#,##0" : "#,##0.00")
            : abs >= 1 ? "#,##0.00"
            : abs >= 0.01 ? "0.0000"
            : "0.000000";

        return $"{sign}{sym}{abs.ToString(fmt, culture)}";
    }

    public static string FormatSignedPrice(double value, AssetCurrency currency, bool compact = false, ResolvedLanguage lang = ResolvedLanguage.Turkish)
    {
        var prefix = value > 0 ? "+" : "";
        return prefix + FormatPrice(value, currency, compact, lang);
    }

    public static string FormatPercent(double value, bool includeSign = true, ResolvedLanguage lang = ResolvedLanguage.Turkish)
    {
        var prefix = includeSign ? (value > 0 ? "+" : (value < 0 ? "-" : "")) : (value < 0 ? "-" : "");
        var culture = CultureFor(lang);
        return $"{prefix}{Math.Abs(value).ToString("0.00", culture)}%";
    }

    public static string FormatQuantity(double value, ResolvedLanguage lang = ResolvedLanguage.Turkish)
    {
        var culture = CultureFor(lang);
        return Math.Abs(Math.Round(value) - value) < 0.00001
            ? value.ToString("#,##0", culture)
            : value.ToString("#,##0.####", culture);
    }

    public static string MaskedCurrency(AssetCurrency currency) => $"{currency.Symbol()} •••••";
}

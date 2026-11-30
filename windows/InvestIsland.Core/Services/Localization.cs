using System.Globalization;
using System.Text.Json.Serialization;

namespace InvestIsland.Core.Services;

[JsonConverter(typeof(JsonStringEnumConverter))]
public enum AppLanguage
{
    System,
    Turkish,
    English
}

public enum ResolvedLanguage
{
    Turkish,
    English
}

public static class LocalizationHelper
{
    public static ResolvedLanguage Resolve(this AppLanguage language)
    {
        return language switch
        {
            AppLanguage.Turkish => ResolvedLanguage.Turkish,
            AppLanguage.English => ResolvedLanguage.English,
            _ => CultureInfo.CurrentUICulture.TwoLetterISOLanguageName.Equals("tr", StringComparison.OrdinalIgnoreCase)
                ? ResolvedLanguage.Turkish
                : ResolvedLanguage.English
        };
    }

    public static string T(this ResolvedLanguage lang, string tr, string en) =>
        lang == ResolvedLanguage.Turkish ? tr : en;

    public static string DisplayName(this AppLanguage language, ResolvedLanguage uiLang) =>
        language switch
        {
            AppLanguage.System => uiLang.T("Otomatik (Sistem Dili)", "Automatic (System)"),
            AppLanguage.Turkish => "Türkçe",
            AppLanguage.English => "English",
            _ => "English"
        };
}

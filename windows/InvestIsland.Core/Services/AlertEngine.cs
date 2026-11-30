using InvestIsland.Core.Models;

namespace InvestIsland.Core.Services;

public static class AlertEngine
{
    public static (List<TriggeredAlert> Triggered, HashSet<string> NewAutoMoveKeys) Evaluate(
        List<PriceAlert> alerts,
        IReadOnlyDictionary<string, MarketQuote> quotes,
        double autoMoveThresholdPercent,
        IReadOnlyDictionary<string, string> trackedSymbols,
        HashSet<string> alreadyNotifiedAutoMoves,
        ResolvedLanguage lang = ResolvedLanguage.Turkish,
        double cooldownSeconds = 900,
        DateTime? nowUtc = null)
    {
        var now = nowUtc ?? DateTime.UtcNow;
        var triggered = new List<TriggeredAlert>();
        var newKeys = new HashSet<string>(alreadyNotifiedAutoMoves);

        foreach (var alert in alerts)
        {
            if (!alert.IsEnabled || !quotes.TryGetValue(alert.Symbol, out var quote)) continue;
            if (alert.LastTriggeredAt.HasValue && (now - alert.LastTriggeredAt.Value).TotalSeconds < cooldownSeconds)
                continue;

            bool matched;
            bool isPositive;
            string message;

            switch (alert.Condition)
            {
                case AlertCondition.PriceAbove:
                    matched = quote.Price >= alert.Threshold;
                    isPositive = true;
                    message = lang.T(
                        $"Hedef fiyat aşıldı ({MarketFormatting.FormatPrice(alert.Threshold, quote.Currency, false, lang)})",
                        $"Target price reached ({MarketFormatting.FormatPrice(alert.Threshold, quote.Currency, false, lang)})"
                    );
                    break;
                case AlertCondition.PriceBelow:
                    matched = quote.Price <= alert.Threshold;
                    isPositive = false;
                    message = lang.T(
                        $"Hedef fiyatın altına indi ({MarketFormatting.FormatPrice(alert.Threshold, quote.Currency, false, lang)})",
                        $"Dropped below target ({MarketFormatting.FormatPrice(alert.Threshold, quote.Currency, false, lang)})"
                    );
                    break;
                case AlertCondition.PercentMoveUp:
                    matched = quote.ChangePercent >= alert.Threshold;
                    isPositive = true;
                    message = lang.T(
                        $"Günlük yükseliş eşiği aşıldı (+{alert.Threshold:0.0}%)",
                        $"Daily gain threshold exceeded (+{alert.Threshold:0.0}%)"
                    );
                    break;
                case AlertCondition.PercentMoveDown:
                    matched = quote.ChangePercent <= -Math.Abs(alert.Threshold);
                    isPositive = false;
                    message = lang.T(
                        $"Günlük düşüş eşiği aşıldı (-{Math.Abs(alert.Threshold):0.0}%)",
                        $"Daily drop threshold exceeded (-{Math.Abs(alert.Threshold):0.0}%)"
                    );
                    break;
                default:
                    matched = Math.Abs(quote.ChangePercent) >= Math.Abs(alert.Threshold);
                    isPositive = quote.ChangePercent >= 0;
                    message = lang.T(
                        $"Sert hareket tespit edildi ({MarketFormatting.FormatPercent(quote.ChangePercent, true, lang)})",
                        $"Sharp move detected ({MarketFormatting.FormatPercent(quote.ChangePercent, true, lang)})"
                    );
                    break;
            }

            if (matched)
            {
                alert.LastTriggeredAt = now;
                triggered.Add(new TriggeredAlert
                {
                    AlertId = alert.Id,
                    Symbol = alert.Symbol,
                    DisplaySymbol = alert.DisplaySymbol,
                    Title = $"{alert.DisplaySymbol} {lang.T("Fiyat Alarmı", "Price Alert")}",
                    Message = string.IsNullOrWhiteSpace(alert.Note) ? message : alert.Note,
                    IsPositive = isPositive,
                    Price = quote.Price,
                    ChangePercent = quote.ChangePercent,
                    Currency = quote.Currency,
                    TriggeredAt = now
                });
            }
        }

        if (autoMoveThresholdPercent > 0)
        {
            var dayBucket = now.ToString("yyyy-MM-dd");
            foreach (var (symbol, display) in trackedSymbols)
            {
                if (!quotes.TryGetValue(symbol, out var quote)) continue;
                if (Math.Abs(quote.ChangePercent) < autoMoveThresholdPercent) continue;

                var dir = quote.ChangePercent >= 0 ? "UP" : "DOWN";
                var key = $"{symbol}_{dir}_{dayBucket}";
                if (!newKeys.Add(key)) continue;

                var verb = quote.ChangePercent >= 0
                    ? lang.T("hızlı yükseldi", "surged")
                    : lang.T("sert düştü", "dropped sharply");

                triggered.Add(new TriggeredAlert
                {
                    Symbol = symbol,
                    DisplaySymbol = display,
                    Title = $"{display} {lang.T("Sert Hareket", "Sharp Move")}",
                    Message = $"{lang.T("Gün içinde", "Intraday")} {verb}: {MarketFormatting.FormatPercent(quote.ChangePercent, true, lang)}",
                    IsPositive = quote.ChangePercent >= 0,
                    Price = quote.Price,
                    ChangePercent = quote.ChangePercent,
                    Currency = quote.Currency,
                    TriggeredAt = now
                });
            }
        }

        return (triggered, newKeys);
    }
}

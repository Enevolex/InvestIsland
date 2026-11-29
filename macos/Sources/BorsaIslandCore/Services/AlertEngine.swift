import Foundation

public struct AlertEvaluationResult: Sendable {
    public var triggered: [TriggeredAlert]
    public var updatedAlerts: [PriceAlert]

    public init(triggered: [TriggeredAlert], updatedAlerts: [PriceAlert]) {
        self.triggered = triggered
        self.updatedAlerts = updatedAlerts
    }
}

public enum AlertEngine {
    public static func evaluate(
        alerts: [PriceAlert],
        quotes: [String: MarketQuote],
        autoMoveThresholdPercent: Double,
        trackedSymbols: [String: String],
        alreadyNotifiedAutoMoves: Set<String>,
        cooldownSeconds: TimeInterval = 900,
        now: Date = Date()
    ) -> (result: AlertEvaluationResult, newAutoMoveKeys: Set<String>) {
        var triggered: [TriggeredAlert] = []
        var updatedAlerts = alerts
        var newAutoMoveKeys = alreadyNotifiedAutoMoves

        for idx in updatedAlerts.indices {
            let alert = updatedAlerts[idx]
            guard alert.isEnabled, let quote = quotes[alert.symbol] else { continue }

            if let last = alert.lastTriggeredAt, now.timeIntervalSince(last) < cooldownSeconds {
                continue
            }

            let matched: Bool
            let isPositive: Bool
            let message: String

            switch alert.condition {
            case .priceAbove:
                matched = quote.price >= alert.threshold
                isPositive = true
                message = "Hedef fiyat aşıldı (\(MarketFormatting.formatPrice(alert.threshold, currency: quote.currency)))"
            case .priceBelow:
                matched = quote.price <= alert.threshold
                isPositive = false
                message = "Hedef fiyatın altına indi (\(MarketFormatting.formatPrice(alert.threshold, currency: quote.currency)))"
            case .percentMoveUp:
                matched = quote.changePercent >= alert.threshold
                isPositive = true
                message = "Günlük yükseliş eşiği aşıldı (+\(String(format: "%.1f", alert.threshold))%)"
            case .percentMoveDown:
                matched = quote.changePercent <= -abs(alert.threshold)
                isPositive = false
                message = "Günlük düşüş eşiği aşıldı (-\(String(format: "%.1f", abs(alert.threshold)))%)"
            case .percentMoveEither:
                matched = abs(quote.changePercent) >= abs(alert.threshold)
                isPositive = quote.changePercent >= 0
                message = "Sert hareket tespit edildi (\(MarketFormatting.formatPercent(quote.changePercent)))"
            }

            if matched {
                updatedAlerts[idx].lastTriggeredAt = now
                triggered.append(
                    TriggeredAlert(
                        alertId: alert.id,
                        symbol: alert.symbol,
                        displaySymbol: alert.displaySymbol,
                        title: "\(alert.displaySymbol) Fiyat Alarmı",
                        message: alert.note.isEmpty ? message : alert.note,
                        isPositive: isPositive,
                        price: quote.price,
                        changePercent: quote.changePercent,
                        currency: quote.currency,
                        triggeredAt: now
                    )
                )
            }
        }

        if autoMoveThresholdPercent > 0 {
            let dayFormatter = DateFormatter()
            dayFormatter.dateFormat = "yyyy-MM-dd"
            let dayBucket = dayFormatter.string(from: now)

            for (symbol, displaySymbol) in trackedSymbols {
                guard let quote = quotes[symbol] else { continue }
                guard abs(quote.changePercent) >= autoMoveThresholdPercent else { continue }

                let direction = quote.changePercent >= 0 ? "UP" : "DOWN"
                let key = "\(symbol)_\(direction)_\(dayBucket)"
                guard !newAutoMoveKeys.contains(key) else { continue }

                newAutoMoveKeys.insert(key)
                let verb = quote.changePercent >= 0 ? "hızlı yükseldi" : "sert düştü"
                triggered.append(
                    TriggeredAlert(
                        symbol: symbol,
                        displaySymbol: displaySymbol,
                        title: "\(displaySymbol) Sert Hareket",
                        message: "Gün içinde \(verb): \(MarketFormatting.formatPercent(quote.changePercent))",
                        isPositive: quote.changePercent >= 0,
                        price: quote.price,
                        changePercent: quote.changePercent,
                        currency: quote.currency,
                        triggeredAt: now
                    )
                )
            }
        }

        return (AlertEvaluationResult(triggered: triggered, updatedAlerts: updatedAlerts), newAutoMoveKeys)
    }
}

import Foundation

public enum MarketFormatting {
    public static func formatPrice(_ value: Double, currency: AssetCurrency, compact: Bool = false) -> String {
        let absValue = abs(value)
        let sign = value < 0 ? "-" : ""

        if compact {
            if absValue >= 1_000_000_000 {
                return "\(sign)\(currency.symbol)\(formatDecimal(absValue / 1_000_000_000, maxFraction: 2))Mr"
            } else if absValue >= 1_000_000 {
                return "\(sign)\(currency.symbol)\(formatDecimal(absValue / 1_000_000, maxFraction: 2))M"
            } else if absValue >= 100_000 {
                return "\(sign)\(currency.symbol)\(formatDecimal(absValue / 1_000, maxFraction: 1))B"
            }
        }

        let fractionDigits: Int
        if absValue >= 1000 {
            fractionDigits = compact ? 0 : 2
        } else if absValue >= 1 {
            fractionDigits = 2
        } else if absValue >= 0.01 {
            fractionDigits = 4
        } else {
            fractionDigits = 6
        }

        return "\(sign)\(currency.symbol)\(formatDecimal(absValue, minFraction: fractionDigits, maxFraction: fractionDigits))"
    }

    public static func formatSignedPrice(_ value: Double, currency: AssetCurrency, compact: Bool = false) -> String {
        let prefix = value > 0 ? "+" : ""
        return prefix + formatPrice(value, currency: currency, compact: compact)
    }

    public static func formatPercent(_ value: Double, includeSign: Bool = true) -> String {
        let prefix = includeSign ? (value > 0 ? "+" : (value < 0 ? "-" : "")) : (value < 0 ? "-" : "")
        return "\(prefix)\(formatDecimal(abs(value), minFraction: 2, maxFraction: 2))%"
    }

    public static func formatQuantity(_ value: Double) -> String {
        if abs(value.rounded() - value) < 0.00001 {
            return formatDecimal(value, minFraction: 0, maxFraction: 0)
        }
        return formatDecimal(value, minFraction: 0, maxFraction: 4)
    }

    public static func maskedCurrency(_ currency: AssetCurrency) -> String {
        "\(currency.symbol) •••••"
    }

    private static func formatDecimal(_ value: Double, minFraction: Int = 0, maxFraction: Int = 2) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.minimumFractionDigits = minFraction
        formatter.maximumFractionDigits = maxFraction
        return formatter.string(from: NSNumber(value: value)) ?? String(format: "%.\(maxFraction)f", value)
    }
}

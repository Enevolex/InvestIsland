import Foundation

public struct ExchangeRates: Sendable {
    public var usdTry: Double
    public var eurTry: Double

    public init(usdTry: Double = 36.0, eurTry: Double = 39.0) {
        self.usdTry = usdTry > 0 ? usdTry : 36.0
        self.eurTry = eurTry > 0 ? eurTry : 39.0
    }

    public func convert(_ amount: Double, from: AssetCurrency, to: AssetCurrency) -> Double {
        if from == to { return amount }

        let inTry: Double
        switch from {
        case .try: inTry = amount
        case .usd: inTry = amount * usdTry
        case .eur: inTry = amount * eurTry
        }

        switch to {
        case .try: return inTry
        case .usd: return inTry / usdTry
        case .eur: return inTry / eurTry
        }
    }
}

public struct PositionValuation: Identifiable, Sendable {
    public var id: UUID { position.id }
    public var position: PortfolioPosition
    public var currentPrice: Double
    public var previousClose: Double
    public var currentValueNative: Double
    public var costBasisNative: Double
    public var currentValueBase: Double
    public var costBasisBase: Double
    public var totalPnLBase: Double
    public var totalPnLPercent: Double
    public var dailyPnLBase: Double
    public var dailyPnLPercent: Double
    public var weightPercent: Double
    public var hasLiveQuote: Bool
}

public struct CategoryAllocation: Identifiable, Sendable {
    public var id: MarketCategory { category }
    public var category: MarketCategory
    public var valueBase: Double
    public var percent: Double
}

public struct PortfolioSummary: Sendable {
    public var baseCurrency: AssetCurrency
    public var totalValue: Double
    public var totalCost: Double
    public var totalPnL: Double
    public var totalPnLPercent: Double
    public var dailyPnL: Double
    public var dailyPnLPercent: Double
    public var positions: [PositionValuation]
    public var allocations: [CategoryAllocation]

    public var isDailyPositive: Bool { dailyPnL >= 0 }
    public var isTotalPositive: Bool { totalPnL >= 0 }
}

public enum PortfolioCalculator {
    public static func calculate(
        positions: [PortfolioPosition],
        quotes: [String: MarketQuote],
        baseCurrency: AssetCurrency,
        rates: ExchangeRates
    ) -> PortfolioSummary {
        var rawValuations: [PositionValuation] = []
        var totalValue: Double = 0
        var totalCost: Double = 0
        var totalPreviousValue: Double = 0
        var totalDailyPnL: Double = 0

        for pos in positions {
            let quote = quotes[pos.symbol]
            let currentPrice = quote?.price ?? pos.averageCost
            let previousClose = quote?.previousClose ?? currentPrice

            let currentValueNative = pos.quantity * currentPrice
            let costBasisNative = pos.quantity * pos.averageCost
            let previousValueNative = pos.quantity * previousClose

            let currentValueBase = rates.convert(currentValueNative, from: pos.currency, to: baseCurrency)
            let costBasisBase = rates.convert(costBasisNative, from: pos.currency, to: baseCurrency)
            let previousValueBase = rates.convert(previousValueNative, from: pos.currency, to: baseCurrency)

            let totalPnLBase = currentValueBase - costBasisBase
            let totalPnLPercent = costBasisBase > 0 ? (totalPnLBase / costBasisBase) * 100.0 : 0

            let dailyPnLBase = currentValueBase - previousValueBase
            let dailyPnLPercent = previousValueBase > 0 ? (dailyPnLBase / previousValueBase) * 100.0 : 0

            totalValue += currentValueBase
            totalCost += costBasisBase
            totalPreviousValue += previousValueBase
            totalDailyPnL += dailyPnLBase

            rawValuations.append(
                PositionValuation(
                    position: pos,
                    currentPrice: currentPrice,
                    previousClose: previousClose,
                    currentValueNative: currentValueNative,
                    costBasisNative: costBasisNative,
                    currentValueBase: currentValueBase,
                    costBasisBase: costBasisBase,
                    totalPnLBase: totalPnLBase,
                    totalPnLPercent: totalPnLPercent,
                    dailyPnLBase: dailyPnLBase,
                    dailyPnLPercent: dailyPnLPercent,
                    weightPercent: 0,
                    hasLiveQuote: quote != nil
                )
            )
        }

        let weightedValuations = rawValuations
            .map { item -> PositionValuation in
                var copy = item
                copy.weightPercent = totalValue > 0 ? (item.currentValueBase / totalValue) * 100.0 : 0
                return copy
            }
            .sorted { $0.currentValueBase > $1.currentValueBase }

        var categoryTotals: [MarketCategory: Double] = [:]
        for item in weightedValuations {
            categoryTotals[item.position.category, default: 0] += item.currentValueBase
        }

        let allocations = MarketCategory.allCases.compactMap { category -> CategoryAllocation? in
            guard let val = categoryTotals[category], val > 0, totalValue > 0 else { return nil }
            return CategoryAllocation(
                category: category,
                valueBase: val,
                percent: (val / totalValue) * 100.0
            )
        }
        .sorted { $0.valueBase > $1.valueBase }

        let totalPnL = totalValue - totalCost
        let totalPnLPercent = totalCost > 0 ? (totalPnL / totalCost) * 100.0 : 0
        let dailyPnLPercent = totalPreviousValue > 0 ? (totalDailyPnL / totalPreviousValue) * 100.0 : 0

        return PortfolioSummary(
            baseCurrency: baseCurrency,
            totalValue: totalValue,
            totalCost: totalCost,
            totalPnL: totalPnL,
            totalPnLPercent: totalPnLPercent,
            dailyPnL: totalDailyPnL,
            dailyPnLPercent: dailyPnLPercent,
            positions: weightedValuations,
            allocations: allocations
        )
    }
}

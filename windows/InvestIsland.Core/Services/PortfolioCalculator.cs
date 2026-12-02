using InvestIsland.Core.Models;

namespace InvestIsland.Core.Services;

public sealed class ExchangeRates
{
    public double UsdTry { get; }
    public double EurTry { get; }

    public ExchangeRates(double usdTry = 36.0, double eurTry = 39.0)
    {
        UsdTry = usdTry > 0 ? usdTry : 36.0;
        EurTry = eurTry > 0 ? eurTry : 39.0;
    }

    public double Convert(double amount, AssetCurrency from, AssetCurrency to)
    {
        if (from == to) return amount;

        double inTry = from switch
        {
            AssetCurrency.TRY => amount,
            AssetCurrency.USD => amount * UsdTry,
            AssetCurrency.EUR => amount * EurTry,
            _ => amount * UsdTry
        };

        return to switch
        {
            AssetCurrency.TRY => inTry,
            AssetCurrency.USD => inTry / UsdTry,
            AssetCurrency.EUR => inTry / EurTry,
            _ => inTry / UsdTry
        };
    }
}

public sealed class PositionValuation
{
    public required PortfolioPosition Position { get; init; }
    public double CurrentPrice { get; init; }
    public double PreviousClose { get; init; }
    public double CurrentValueBase { get; init; }
    public double CostBasisBase { get; init; }
    public double TotalPnLBase { get; init; }
    public double TotalPnLPercent { get; init; }
    public double DailyPnLBase { get; init; }
    public double DailyPnLPercent { get; init; }
    public double WeightPercent { get; set; }
}

public sealed class CategoryAllocation
{
    public MarketCategory Category { get; init; }
    public double ValueBase { get; init; }
    public double Percent { get; init; }
}

public sealed class PortfolioSummary
{
    public AssetCurrency BaseCurrency { get; init; }
    public double TotalValue { get; init; }
    public double TotalCost { get; init; }
    public double TotalPnL { get; init; }
    public double TotalPnLPercent { get; init; }
    public double DailyPnL { get; init; }
    public double DailyPnLPercent { get; init; }
    public List<PositionValuation> Positions { get; init; } = new();
    public List<CategoryAllocation> Allocations { get; init; } = new();

    public bool IsDailyPositive => DailyPnL >= 0;
    public bool IsTotalPositive => TotalPnL >= 0;
}

public static class PortfolioCalculator
{
    public static PortfolioSummary Calculate(
        IEnumerable<PortfolioPosition> positions,
        IReadOnlyDictionary<string, MarketQuote> quotes,
        AssetCurrency baseCurrency,
        ExchangeRates rates)
    {
        var valuations = new List<PositionValuation>();
        double totalValue = 0;
        double totalCost = 0;
        double totalPrevValue = 0;
        double totalDailyPnL = 0;

        foreach (var pos in positions)
        {
            quotes.TryGetValue(pos.Symbol, out var quote);
            var currentPrice = quote?.Price ?? pos.AverageCost;
            var prevClose = quote?.PreviousClose ?? currentPrice;

            var currBase = rates.Convert(pos.Quantity * currentPrice, pos.Currency, baseCurrency);
            var costBase = rates.Convert(pos.Quantity * pos.AverageCost, pos.Currency, baseCurrency);
            var prevBase = rates.Convert(pos.Quantity * prevClose, pos.Currency, baseCurrency);

            var totalPnLBase = currBase - costBase;
            var totalPnLPct = costBase > 0 ? (totalPnLBase / costBase) * 100.0 : 0.0;
            var dailyPnLBase = currBase - prevBase;
            var dailyPnLPct = prevBase > 0 ? (dailyPnLBase / prevBase) * 100.0 : 0.0;

            totalValue += currBase;
            totalCost += costBase;
            totalPrevValue += prevBase;
            totalDailyPnL += dailyPnLBase;

            valuations.Add(new PositionValuation
            {
                Position = pos,
                CurrentPrice = currentPrice,
                PreviousClose = prevClose,
                CurrentValueBase = currBase,
                CostBasisBase = costBase,
                TotalPnLBase = totalPnLBase,
                TotalPnLPercent = totalPnLPct,
                DailyPnLBase = dailyPnLBase,
                DailyPnLPercent = dailyPnLPct
            });
        }

        foreach (var v in valuations)
            v.WeightPercent = totalValue > 0 ? (v.CurrentValueBase / totalValue) * 100.0 : 0;

        valuations.Sort((a, b) => b.CurrentValueBase.CompareTo(a.CurrentValueBase));

        var allocations = valuations
            .GroupBy(v => v.Position.Category)
            .Select(g =>
            {
                var val = g.Sum(x => x.CurrentValueBase);
                return new CategoryAllocation
                {
                    Category = g.Key,
                    ValueBase = val,
                    Percent = totalValue > 0 ? (val / totalValue) * 100.0 : 0
                };
            })
            .Where(a => a.ValueBase > 0)
            .OrderByDescending(a => a.ValueBase)
            .ToList();

        var totalPnL = totalValue - totalCost;
        var totalPnLPercent = totalCost > 0 ? (totalPnL / totalCost) * 100.0 : 0.0;
        var dailyPnLPercent = totalPrevValue > 0 ? (totalDailyPnL / totalPrevValue) * 100.0 : 0.0;

        return new PortfolioSummary
        {
            BaseCurrency = baseCurrency,
            TotalValue = totalValue,
            TotalCost = totalCost,
            TotalPnL = totalPnL,
            TotalPnLPercent = totalPnLPercent,
            DailyPnL = totalDailyPnL,
            DailyPnLPercent = dailyPnLPercent,
            Positions = valuations,
            Allocations = allocations
        };
    }
}

public static class TopMoverSelector
{
    public static (WatchlistItem Item, MarketQuote Quote)? SelectTopMover(
        IEnumerable<WatchlistItem> items,
        IReadOnlyDictionary<string, MarketQuote> quotes,
        TopMoverDirection direction)
    {
        var pairs = new List<(WatchlistItem Item, MarketQuote Quote)>();
        foreach (var item in items)
        {
            if (quotes.TryGetValue(item.Symbol, out var q))
                pairs.Add((item, q));
        }

        if (pairs.Count == 0) return null;

        return direction switch
        {
            TopMoverDirection.TopGainer => pairs.OrderByDescending(p => p.Quote.ChangePercent).First(),
            TopMoverDirection.TopLoser => pairs.OrderBy(p => p.Quote.ChangePercent).First(),
            _ => pairs.OrderByDescending(p => Math.Abs(p.Quote.ChangePercent)).First()
        };
    }
}

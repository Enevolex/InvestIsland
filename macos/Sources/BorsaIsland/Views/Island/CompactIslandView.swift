import BorsaIslandCore
import SwiftUI

public struct CompactIslandView: View {
    @ObservedObject var appState: AppState
    let metrics: IslandMetrics

    public var body: some View {
        Group {
            if metrics.usesNotchStyle {
                notchCompactLayout
            } else {
                floatingPillLayout
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            appState.expandIsland()
        }
    }

    // MARK: - Notch Mode (Left Wing + Physical Notch Gap + Right Wing)

    @ViewBuilder
    private var notchCompactLayout: some View {
        switch appState.settings.compactMode {
        case .minimal:
            HStack {
                Spacer()
                Capsule()
                    .fill(statusDotColor.opacity(0.7))
                    .frame(width: 24, height: 3)
                    .padding(.bottom, 5)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)

        case .portfolioSummary:
            let summary = appState.portfolioSummary
            HStack(spacing: 0) {
                // Left wing — left-aligned cleanly away from curved edge
                HStack(spacing: 5) {
                    Circle()
                        .fill(summary.isDailyPositive ? IslandPalette.positive : IslandPalette.negative)
                        .frame(width: 6, height: 6)
                    Text(
                        appState.settings.privacyMode
                            ? MarketFormatting.maskedCurrency(summary.baseCurrency)
                            : MarketFormatting.formatPrice(summary.totalValue, currency: summary.baseCurrency, compact: true)
                    )
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundColor(.white)
                    .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 18)
                .padding(.trailing, 8)

                Spacer()
                    .frame(width: metrics.physicalNotchWidth)

                // Right wing — right-aligned symmetrically away from curved edge
                HStack(spacing: 4) {
                    Image(systemName: summary.isDailyPositive ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                        .font(.system(size: 7))
                    Text(MarketFormatting.formatPercent(summary.dailyPnLPercent))
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .lineLimit(1)
                }
                .foregroundColor(summary.isDailyPositive ? IslandPalette.positive : IslandPalette.negative)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 8)
                .padding(.trailing, 18)
            }
            .frame(maxHeight: .infinity)

        case .pinnedAsset:
            assetNotchWings(item: appState.pinnedItem, badgeIcon: "pin.fill", badgeTint: IslandPalette.gold)

        case .watchlist, .popularMarkets:
            listModeNotchView(isPopular: appState.settings.compactMode == .popularMarkets)
        }
    }

    @ViewBuilder
    private func listModeNotchView(isPopular: Bool) -> some View {
        switch appState.settings.listTransitionStyle {
        case .fade:
            assetNotchWings(
                item: appState.currentRotatingItem,
                badgeIcon: isPopular ? "flame.fill" : nil,
                badgeTint: IslandPalette.gold
            )
            .id("\(appState.settings.compactMode.rawValue)-\(appState.currentRotatingItem?.symbol ?? "empty")")
            .transition(
                .asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 6)),
                    removal: .opacity.combined(with: .offset(y: -6))
                )
            )
            .animation(.spring(response: 0.40, dampingFraction: 0.84), value: appState.currentRotatingItem?.symbol)

        case .topMover:
            let top = appState.currentTopMover
            assetNotchWings(
                item: top?.item ?? appState.activeListItems.first,
                badgeIcon: "bolt.fill",
                badgeTint: IslandPalette.gold
            )

        case .marquee:
            // Seamless marquee flowing across BOTH sides of the physical notch
            ZStack {
                MarqueeTickerView(
                    items: appState.activeListItems,
                    quotes: appState.quotes,
                    speed: appState.settings.marqueeSpeed
                )
                .padding(.horizontal, 14)

                // Center physical notch mask with soft horizontal edge fades
                HStack(spacing: 0) {
                    LinearGradient(
                        colors: [Color.black.opacity(0), Color.black],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 12)

                    Color.black
                        .frame(width: max(0, metrics.physicalNotchWidth - 8))

                    LinearGradient(
                        colors: [Color.black, Color.black.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 12)
                }
                .allowsHitTesting(false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func assetNotchWings(item: WatchlistItem?, badgeIcon: String? = nil, badgeTint: Color = IslandPalette.gold) -> some View {
        let quote = item.flatMap { appState.quotes[$0.symbol] }
        let isPositive = quote?.isPositive ?? true
        let color = isPositive ? IslandPalette.positive : IslandPalette.negative

        HStack(spacing: 0) {
            // Left wing: left-aligned so short symbols never leave awkward outer dead space
            HStack(spacing: 5) {
                if let badgeIcon {
                    Image(systemName: badgeIcon)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(badgeTint)
                } else {
                    Circle()
                        .fill(color)
                        .frame(width: 6, height: 6)
                }
                Text(item?.displaySymbol ?? "BORSA")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 18)
            .padding(.trailing, 8)

            Spacer()
                .frame(width: metrics.physicalNotchWidth)

            // Right wing: right-aligned symmetrically
            HStack(spacing: 5) {
                if let quote {
                    Text(MarketFormatting.formatPrice(quote.price, currency: quote.currency, compact: true))
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white.opacity(0.92))
                        .lineLimit(1)
                    Text(MarketFormatting.formatPercent(quote.changePercent))
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(color)
                        .lineLimit(1)
                } else {
                    Text(appState.t("Yükleniyor...", "Loading..."))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(IslandPalette.subtleText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.leading, 8)
            .padding(.trailing, 18)
        }
        .frame(maxHeight: .infinity)
    }

    // MARK: - Floating Pill Mode (Non-Notch Screens)

    @ViewBuilder
    private var floatingPillLayout: some View {
        switch appState.settings.compactMode {
        case .minimal:
            HStack(spacing: 6) {
                Circle()
                    .fill(statusDotColor)
                    .frame(width: 6, height: 6)
                Text("InvestIsland")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.88))
            }
            .padding(.horizontal, 14)

        case .portfolioSummary:
            let summary = appState.portfolioSummary
            let color = summary.isDailyPositive ? IslandPalette.positive : IslandPalette.negative
            HStack(spacing: 8) {
                Image(systemName: "briefcase.fill")
                    .font(.system(size: 10.5))
                    .foregroundColor(color)

                Text(
                    appState.settings.privacyMode
                        ? MarketFormatting.maskedCurrency(summary.baseCurrency)
                        : MarketFormatting.formatPrice(summary.totalValue, currency: summary.baseCurrency, compact: true)
                )
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)

                Spacer(minLength: 4)

                HStack(spacing: 3) {
                    Image(systemName: summary.isDailyPositive ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                        .font(.system(size: 7))
                    Text(MarketFormatting.formatPercent(summary.dailyPnLPercent))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundColor(color)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(color.opacity(0.16), in: Capsule())
            }
            .padding(.horizontal, 15)

        case .pinnedAsset:
            assetPillContent(item: appState.pinnedItem, badgeIcon: "pin.fill", badgeLabel: nil)

        case .watchlist, .popularMarkets:
            listModePillView(isPopular: appState.settings.compactMode == .popularMarkets)
        }
    }

    @ViewBuilder
    private func listModePillView(isPopular: Bool) -> some View {
        switch appState.settings.listTransitionStyle {
        case .fade:
            assetPillContent(
                item: appState.currentRotatingItem,
                badgeIcon: isPopular ? "flame.fill" : nil,
                badgeLabel: nil
            )
            .id("\(appState.settings.compactMode.rawValue)-\(appState.currentRotatingItem?.symbol ?? "empty")")
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.45), value: appState.currentRotatingItem?.symbol)

        case .topMover:
            let top = appState.currentTopMover
            assetPillContent(
                item: top?.item ?? appState.activeListItems.first,
                badgeIcon: "bolt.fill",
                badgeLabel: isPopular ? "POP" : "TOP"
            )

        case .marquee:
            MarqueeTickerView(
                items: appState.activeListItems,
                quotes: appState.quotes,
                speed: appState.settings.marqueeSpeed
            )
            .padding(.horizontal, 12)
        }
    }

    @ViewBuilder
    private func assetPillContent(item: WatchlistItem?, badgeIcon: String?, badgeLabel: String?) -> some View {
        let quote = item.flatMap { appState.quotes[$0.symbol] }
        let isPositive = quote?.isPositive ?? true
        let color = isPositive ? IslandPalette.positive : IslandPalette.negative

        HStack(spacing: 7) {
            if let badgeIcon {
                Image(systemName: badgeIcon)
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(IslandPalette.gold)
            } else {
                Circle()
                    .fill(color)
                    .frame(width: 6.5, height: 6.5)
            }

            if let badgeLabel {
                Text(badgeLabel)
                    .font(.system(size: 8.5, weight: .black, design: .rounded))
                    .foregroundColor(IslandPalette.gold)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(IslandPalette.gold.opacity(0.16), in: Capsule())
            }

            Text(item?.displaySymbol ?? "BORSA")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)

            Spacer(minLength: 4)

            if let quote {
                Text(MarketFormatting.formatPrice(quote.price, currency: quote.currency, compact: true))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white.opacity(0.95))
                    .lineLimit(1)

                Text(MarketFormatting.formatPercent(quote.changePercent))
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(color)
                    .padding(.horizontal, 6.5)
                    .padding(.vertical, 2.5)
                    .background(color.opacity(0.16), in: Capsule())
                    .lineLimit(1)
            } else {
                ProgressView()
                    .controlSize(.mini)
                    .tint(.white)
            }
        }
        .padding(.horizontal, 15)
    }

    private var statusDotColor: Color {
        appState.portfolioSummary.isDailyPositive ? IslandPalette.positive : IslandPalette.negative
    }
}

// MARK: - Smooth Horizontal Marquee Ticker

private struct MarqueeTickerView: View {
    let items: [WatchlistItem]
    let quotes: [String: MarketQuote]
    let speed: Double

    @State private var contentWidth: CGFloat = 0
    @State private var anchorDate = Date()

    var body: some View {
        GeometryReader { geo in
            let safeWidth = max(contentWidth, 1)
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                let elapsed = context.date.timeIntervalSince(anchorDate)
                let ptsPerSec = max(16.0, speed)
                let rawOffset = CGFloat(elapsed * ptsPerSec)
                let loopWidth = safeWidth + 26
                let shift = rawOffset.truncatingRemainder(dividingBy: max(loopWidth, 1))

                HStack(spacing: 26) {
                    tickerStrip
                        .background(
                            GeometryReader { proxy in
                                Color.clear
                                    .onAppear { contentWidth = proxy.size.width }
                                    .onChange(of: items.count) { _, _ in contentWidth = proxy.size.width }
                            }
                        )
                    tickerStrip
                }
                .fixedSize(horizontal: true, vertical: false)
                .offset(x: -shift)
                .frame(height: geo.size.height, alignment: .center)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .black, location: 0.06),
                        .init(color: .black, location: 0.94),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
        }
    }

    private var tickerStrip: some View {
        HStack(spacing: 18) {
            ForEach(items) { item in
                let quote = quotes[item.symbol]
                let isPositive = quote?.isPositive ?? true
                let color = isPositive ? IslandPalette.positive : IslandPalette.negative

                HStack(spacing: 4.5) {
                    Circle()
                        .fill(color)
                        .frame(width: 5, height: 5)
                    Text(item.displaySymbol)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    if let quote {
                        Text(MarketFormatting.formatPrice(quote.price, currency: quote.currency, compact: true))
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.white.opacity(0.86))
                        Text(MarketFormatting.formatPercent(quote.changePercent))
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(color)
                    }
                }
            }
        }
    }
}

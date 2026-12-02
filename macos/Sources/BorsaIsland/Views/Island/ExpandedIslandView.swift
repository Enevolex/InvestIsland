import BorsaIslandCore
import SwiftUI

public struct ExpandedIslandView: View {
    @ObservedObject var appState: AppState
    let metrics: IslandMetrics
    @Namespace private var tabNamespace
    @Namespace private var modeNamespace

    private var sidePadding: CGFloat {
        metrics.usesNotchStyle ? 24 : 16
    }

    public var body: some View {
        VStack(spacing: 0) {
            if metrics.usesNotchStyle {
                Spacer().frame(height: max(22, metrics.physicalNotchHeight - 6))
            }

            headerBar
                .padding(.horizontal, sidePadding)
                .padding(.top, metrics.usesNotchStyle ? 4 : 12)
                .padding(.bottom, 7)

            quickModeRibbon
                .padding(.horizontal, sidePadding)
                .padding(.bottom, 7)

            Divider()
                .background(Color.white.opacity(0.08))
                .padding(.horizontal, metrics.usesNotchStyle ? 12 : 0)

            Group {
                if let symbol = appState.detailSymbol {
                    assetDetailView(symbol: symbol)
                        .transition(.asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .trailing)),
                            removal: .opacity.combined(with: .move(edge: .trailing))
                        ))
                } else {
                    switch appState.selectedTab {
                    case .portfolio:
                        portfolioTabView
                            .transition(.opacity.combined(with: .offset(y: 4)))
                    case .watchlist:
                        watchlistTabView
                            .transition(.opacity.combined(with: .offset(y: 4)))
                    case .news:
                        newsTabView
                            .transition(.opacity.combined(with: .offset(y: 4)))
                    case .alerts:
                        alertsTabView
                            .transition(.opacity.combined(with: .offset(y: 4)))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: appState.selectedTab)
            .animation(.spring(response: 0.30, dampingFraction: 0.84), value: appState.detailSymbol)

            footerBar
                .padding(.horizontal, sidePadding + 4)
                .padding(.top, 8)
                .padding(.bottom, 14)
                .background(Color.white.opacity(0.03))
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(IslandTab.allCases) { tab in
                    let isSelected = appState.detailSymbol == nil && appState.selectedTab == tab
                    Button {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                            appState.detailSymbol = nil
                            appState.selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 3.5) {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 9.5, weight: .semibold))
                            Text(tab.title(in: appState.lang))
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        }
                        .foregroundColor(isSelected ? .black : .white.opacity(0.74))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color.white)
                                    .matchedGeometryEffect(id: "activeTabPill", in: tabNamespace)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2.5)
            .background(Color.white.opacity(0.08), in: Capsule())

            Spacer()

            HStack(spacing: 5) {
                iconButton(
                    systemImage: appState.settings.privacyMode ? "eye.slash.fill" : "eye",
                    help: appState.settings.privacyMode ? appState.t("Tutarları Göster", "Show Balances") : appState.t("Gizlilik Modu", "Privacy Mode")
                ) {
                    appState.settings.privacyMode.toggle()
                }

                iconButton(
                    systemImage: "sparkles",
                    help: appState.t("Mod & Gösterim Sihirbazı", "Setup & Mode Wizard")
                ) {
                    appState.collapseIsland()
                    appState.openOnboarding()
                }

                iconButton(
                    systemImage: "arrow.clockwise",
                    help: appState.t("Verileri Yenile", "Refresh Data"),
                    spinning: appState.isRefreshing
                ) {
                    Task { await appState.refreshMarketData() }
                }

                iconButton(
                    systemImage: "slider.horizontal.3",
                    help: appState.t("Portföy & Ayarlar", "Portfolio & Settings")
                ) {
                    appState.collapseIsland()
                    appState.openManagement(section: .portfolio)
                }
            }
        }
    }

    // MARK: - Quick Compact Mode & Flow Switcher Ribbon

    private var quickModeRibbon: some View {
        HStack(spacing: 5) {
            modeChip(mode: .portfolioSummary, short: appState.t("Portföy", "Portfolio"))
            modeChip(mode: .watchlist, short: appState.t("Takip", "Watchlist"))
            modeChip(mode: .popularMarkets, short: appState.t("Popüler", "Popular"))
            modeChip(mode: .pinnedAsset, short: appState.t("Sabit", "Pinned"))

            Spacer(minLength: 4)

            if appState.settings.compactMode.usesListFlow {
                HStack(spacing: 3) {
                    ForEach(ListTransitionStyle.allCases) { style in
                        let selected = appState.settings.listTransitionStyle == style
                        Button {
                            appState.settings.listTransitionStyle = style
                        } label: {
                            Image(systemName: style.systemImage)
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundColor(selected ? .black : .white.opacity(0.7))
                                .frame(width: 22, height: 19)
                                .background(selected ? IslandPalette.gold : Color.white.opacity(0.09), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .help(style.title(in: appState.lang))
                    }
                }
            }
        }
    }

    private func modeChip(mode: CompactDisplayMode, short: String) -> some View {
        let selected = appState.settings.compactMode == mode
        return Button {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                appState.settings.compactMode = mode
            }
        } label: {
            Text(short)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .foregroundColor(selected ? .white : .white.opacity(0.58))
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3)
                .background {
                    if selected {
                        Capsule()
                            .fill(IslandPalette.accent.opacity(0.88))
                            .matchedGeometryEffect(id: "activeModePill", in: modeNamespace)
                    } else {
                        Capsule()
                            .fill(Color.white.opacity(0.06))
                    }
                }
        }
        .buttonStyle(.plain)
        .help(mode.title(in: appState.lang))
    }

    private func iconButton(
        systemImage: String,
        help: String,
        spinning: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(.white.opacity(0.82))
                .rotationEffect(.degrees(spinning ? 360 : 0))
                .animation(spinning ? .linear(duration: 0.9).repeatForever(autoreverses: false) : .default, value: spinning)
                .frame(width: 23, height: 23)
                .background(Color.white.opacity(0.08), in: Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    // MARK: - Portfolio Tab

    private var portfolioTabView: some View {
        let summary = appState.portfolioSummary
        let privacy = appState.settings.privacyMode

        return VStack(spacing: 9) {
            VStack(spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.t("TOPLAM PORTFÖY", "TOTAL PORTFOLIO"))
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .tracking(0.8)
                            .foregroundColor(IslandPalette.subtleText)

                        Text(
                            privacy
                                ? MarketFormatting.maskedCurrency(summary.baseCurrency)
                                : MarketFormatting.formatPrice(summary.totalValue, currency: summary.baseCurrency)
                        )
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)
                    }

                    Spacer()

                    Button {
                        appState.settings.baseCurrency = appState.settings.baseCurrency == .try ? .usd : .try
                    } label: {
                        Text(appState.settings.baseCurrency == .try ? "₺ TRY" : "$ USD")
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    pnlBadge(
                        label: appState.t("Günlük", "Daily"),
                        amount: privacy ? "•••" : MarketFormatting.formatSignedPrice(summary.dailyPnL, currency: summary.baseCurrency, compact: true),
                        percent: MarketFormatting.formatPercent(summary.dailyPnLPercent),
                        isPositive: summary.isDailyPositive
                    )

                    pnlBadge(
                        label: appState.t("Toplam K/Z", "Total P&L"),
                        amount: privacy ? "•••" : MarketFormatting.formatSignedPrice(summary.totalPnL, currency: summary.baseCurrency, compact: true),
                        percent: MarketFormatting.formatPercent(summary.totalPnLPercent),
                        isPositive: summary.isTotalPositive
                    )
                }

                if !summary.allocations.isEmpty {
                    VStack(spacing: 4) {
                        GeometryReader { geo in
                            HStack(spacing: 2) {
                                ForEach(summary.allocations) { alloc in
                                    Capsule()
                                        .fill(IslandPalette.categoryColor(alloc.category.rawValue))
                                        .frame(width: max(8, geo.size.width * CGFloat(alloc.percent / 100.0) - 2))
                                }
                            }
                        }
                        .frame(height: 5)

                        HStack(spacing: 10) {
                            ForEach(summary.allocations) { alloc in
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(IslandPalette.categoryColor(alloc.category.rawValue))
                                        .frame(width: 5.5, height: 5.5)
                                    Text("\(alloc.category.shortTitle(in: appState.lang)) \(Int(alloc.percent.rounded()))%")
                                        .font(.system(size: 9.5, weight: .medium))
                                        .foregroundColor(IslandPalette.subtleText)
                                }
                            }
                            Spacer()
                        }
                    }
                }
            }
            .padding(10)
            .background(IslandPalette.cardSurface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(IslandPalette.cardBorder, lineWidth: 0.7)
            )
            .padding(.horizontal, sidePadding)
            .padding(.top, 9)

            if summary.positions.isEmpty {
                VStack(spacing: 8) {
                    Text(appState.t("Portföyünde henüz pozisyon yok", "No positions in your portfolio yet"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                    Button(appState.t("Pozisyon Ekle", "Add Position")) {
                        appState.collapseIsland()
                        appState.openManagement(section: .portfolio)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 5) {
                        ForEach(summary.positions) { item in
                            positionRow(item, baseCurrency: summary.baseCurrency, privacy: privacy)
                        }
                    }
                    .padding(.horizontal, sidePadding)
                    .padding(.bottom, 8)
                }
            }
        }
    }

    private func pnlBadge(label: String, amount: String, percent: String, isPositive: Bool) -> some View {
        let color = isPositive ? IslandPalette.positive : IslandPalette.negative
        return HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(IslandPalette.subtleText)
            Spacer(minLength: 2)
            Text(amount)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white.opacity(0.92))
            Text(percent)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity)
        .background(color.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func positionRow(_ item: PositionValuation, baseCurrency: AssetCurrency, privacy: Bool) -> some View {
        let color = item.dailyPnLPercent >= 0 ? IslandPalette.positive : IslandPalette.negative
        let quote = appState.quotes[item.position.symbol]

        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                appState.openDetail(for: item.position.symbol)
            }
        } label: {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(IslandPalette.categoryColor(item.position.category.rawValue))
                    .frame(width: 3, height: 24)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(item.position.displaySymbol)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text("\(MarketFormatting.formatQuantity(item.position.quantity)) adet · \(MarketFormatting.formatPrice(item.currentPrice, currency: item.position.currency))")
                        .font(.system(size: 10, weight: .medium))
                        .monospacedDigit()
                        .foregroundColor(IslandPalette.subtleText)
                }

                Spacer(minLength: 4)

                SparklineView(
                    points: quote?.sparkline ?? [],
                    isPositive: item.dailyPnLPercent >= 0,
                    lineWidth: 1.4,
                    showAreaGradient: false
                )
                .frame(width: 44, height: 18)

                VStack(alignment: .trailing, spacing: 1.5) {
                    Text(
                        privacy
                            ? MarketFormatting.maskedCurrency(baseCurrency)
                            : MarketFormatting.formatPrice(item.currentValueBase, currency: baseCurrency, compact: true)
                    )
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.white)

                    Text("K/Z \(MarketFormatting.formatPercent(item.totalPnLPercent))")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(item.totalPnLBase >= 0 ? IslandPalette.positive : IslandPalette.negative)
                }
                .frame(minWidth: 74, alignment: .trailing)

                Text(MarketFormatting.formatPercent(item.dailyPnLPercent))
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(color.opacity(0.14), in: Capsule())
                    .frame(minWidth: 52, alignment: .trailing)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Watchlist Tab

    private var watchlistTabView: some View {
        VStack(spacing: 8) {
            HStack(spacing: 5) {
                filterPill(title: appState.t("Tümü", "All"), category: nil)
                ForEach(MarketCategory.allCases) { cat in
                    filterPill(title: cat.shortTitle(in: appState.lang), category: cat)
                }
                Spacer()
                Button {
                    appState.collapseIsland()
                    appState.openManagement(section: .markets)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 22, height: 22)
                        .background(IslandPalette.accent.opacity(0.85), in: Circle())
                }
                .buttonStyle(.plain)
                .help(appState.t("Yeni Sembol Ara ve Ekle", "Search & Add Symbol"))
            }
            .padding(.horizontal, sidePadding)
            .padding(.top, 9)

            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 5) {
                    ForEach(appState.filteredWatchlist) { item in
                        watchlistRow(item)
                    }
                }
                .padding(.horizontal, sidePadding)
                .padding(.bottom, 8)
            }
        }
    }

    private func filterPill(title: String, category: MarketCategory?) -> some View {
        let isSelected = appState.selectedCategoryFilter == category
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                appState.selectedCategoryFilter = category
            }
        } label: {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundColor(isSelected ? .black : .white.opacity(0.75))
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4)
                .background(
                    isSelected ? Color.white : Color.white.opacity(0.08),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private func watchlistRow(_ item: WatchlistItem) -> some View {
        let quote = appState.quotes[item.symbol]
        let isPositive = quote?.isPositive ?? true
        let color = isPositive ? IslandPalette.positive : IslandPalette.negative
        let isPinned = appState.settings.pinnedSymbol == item.symbol

        return HStack(spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    appState.openDetail(for: item.symbol)
                }
            } label: {
                HStack(spacing: 9) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(IslandPalette.categoryColor(item.category.rawValue))
                        .frame(width: 3, height: 24)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.displaySymbol)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(item.name)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(IslandPalette.subtleText)
                            .lineLimit(1)
                    }
                    .frame(minWidth: 96, alignment: .leading)

                    Spacer(minLength: 4)

                    SparklineView(
                        points: quote?.sparkline ?? [],
                        isPositive: isPositive,
                        lineWidth: 1.5,
                        showAreaGradient: true
                    )
                    .frame(width: 56, height: 22)

                    VStack(alignment: .trailing, spacing: 1) {
                        if let quote {
                            Text(MarketFormatting.formatPrice(quote.price, currency: quote.currency))
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(.white)

                            Text(MarketFormatting.formatPercent(quote.changePercent))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundColor(color)
                        } else {
                            Text("—")
                                .foregroundColor(IslandPalette.subtleText)
                        }
                    }
                    .frame(minWidth: 74, alignment: .trailing)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                appState.pinSymbol(item.symbol)
            } label: {
                Image(systemName: isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(isPinned ? IslandPalette.gold : .white.opacity(0.35))
                    .frame(width: 22, height: 22)
                    .background(isPinned ? IslandPalette.gold.opacity(0.15) : Color.clear, in: Circle())
            }
            .buttonStyle(.plain)
            .help(isPinned ? "Ada'ya Sabitli" : "Ada'ya Sabitle")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6.5)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    // MARK: - News Tab

    private var newsTabView: some View {
        VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(appState.t("Önemli Piyasa Haberleri", "Market News"))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(
                        appState.settings.newsNotificationsEnabled
                            ? "\(appState.settings.enabledNewsSources.map(\.title).joined(separator: ", "))"
                            : appState.t("Haber bildirimleri kapalı", "News alerts off")
                    )
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundColor(IslandPalette.subtleText)
                    .lineLimit(1)
                }

                Spacer()

                Toggle("", isOn: $appState.settings.newsNotificationsEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .help(appState.t("Önemli Haber Bildirimlerini Aç/Kapat", "Toggle Breaking News Alerts"))

                Button {
                    Task { await appState.refreshNews(notifyNewImportant: false) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 24, height: 24)
                        .background(Color.white.opacity(0.10), in: Circle())
                }
                .buttonStyle(.plain)
                .help(appState.t("Haberleri Yenile", "Refresh News"))
            }
            .padding(.horizontal, sidePadding)
            .padding(.top, 9)

            if appState.newsItems.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "newspaper")
                        .font(.system(size: 24))
                        .foregroundColor(.white.opacity(0.35))
                    Text(appState.t("Haber akışı yükleniyor...", "Loading market news..."))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 6) {
                        ForEach(appState.newsItems) { item in
                            Button {
                                appState.openNewsLink(item)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        if item.isPersonalizedMatch {
                                            Text(appState.t("★ SANA ÖZEL", "★ FOR YOU"))
                                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(IslandPalette.accent, in: Capsule())
                                        }
                                        if item.isImportant {
                                            Text(appState.t("ÖNEMLİ", "BREAKING"))
                                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                                .foregroundColor(.black)
                                                .padding(.horizontal, 5)
                                                .padding(.vertical, 1)
                                                .background(IslandPalette.gold, in: Capsule())
                                        }
                                        if let sym = item.relatedSymbol, !sym.isEmpty {
                                            Text(sym)
                                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                                .foregroundColor(IslandPalette.accent)
                                        }
                                        Text(item.publisher)
                                            .font(.system(size: 9.5, weight: .medium))
                                            .foregroundColor(IslandPalette.subtleText)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.publishedAt.formatted(date: .omitted, time: .shortened))
                                            .font(.system(size: 9.5))
                                            .monospacedDigit()
                                            .foregroundColor(IslandPalette.subtleText)
                                    }

                                    Text(item.title)
                                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                        .foregroundColor(.white)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, sidePadding)
                    .padding(.bottom, 8)
                }
            }
        }
    }

    // MARK: - Asset Detail View (Inline inside Island)

    private func assetDetailView(symbol: String) -> some View {
        let meta = appState.displayName(for: symbol)
        let quote = appState.quotes[symbol]
        let isPositive = quote?.isPositive ?? true
        let color = isPositive ? IslandPalette.positive : IslandPalette.negative
        let isPinned = appState.settings.pinnedSymbol == symbol

        return VStack(spacing: 9) {
            HStack {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        appState.closeDetail()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(appState.t("Geri", "Back"))
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(.white.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.09), in: Capsule())
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 0.5) {
                    HStack(spacing: 5) {
                        Text(meta.displaySymbol)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        Text(meta.category.shortTitle)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(IslandPalette.categoryColor(meta.category.rawValue))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(IslandPalette.categoryColor(meta.category.rawValue).opacity(0.16), in: Capsule())
                    }
                    Text(meta.name)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(IslandPalette.subtleText)
                        .lineLimit(1)
                }

                Spacer()

                if let quote {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(MarketFormatting.formatPrice(quote.price, currency: quote.currency))
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(.white)
                        Text("\(MarketFormatting.formatSignedPrice(quote.change, currency: quote.currency)) (\(MarketFormatting.formatPercent(quote.changePercent)))")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(color)
                    }
                }
            }
            .padding(.horizontal, sidePadding)
            .padding(.top, 9)

            VStack(spacing: 6) {
                HStack {
                    HStack(spacing: 4) {
                        ForEach(ChartRange.allCases) { range in
                            let selected = appState.detailRange == range
                            Button {
                                appState.selectDetailRange(range)
                            } label: {
                                Text(range.label)
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(selected ? .black : .white.opacity(0.7))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(selected ? Color.white : Color.white.opacity(0.08), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Spacer()

                    if appState.isLoadingDetailChart {
                        ProgressView()
                            .controlSize(.mini)
                            .tint(.white)
                    } else if let quote {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(quote.isMarketOpen ? IslandPalette.positive : Color.gray)
                                .frame(width: 5.5, height: 5.5)
                            Text(quote.isMarketOpen ? appState.t("Piyasa Açık", "Market Open") : appState.t("Piyasa Kapalı", "Market Closed"))
                                .font(.system(size: 9.5, weight: .medium))
                                .foregroundColor(IslandPalette.subtleText)
                        }
                    }
                }

                SparklineView(
                    points: appState.detailSparkline.isEmpty ? (quote?.sparkline ?? []) : appState.detailSparkline,
                    isPositive: isPositive,
                    lineWidth: 2.0,
                    showAreaGradient: true,
                    showEndDot: true
                )
                .frame(height: 80)
            }
            .padding(10)
            .background(IslandPalette.cardSurface, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .padding(.horizontal, sidePadding)

            if let quote {
                HStack(spacing: 8) {
                    statChip(title: appState.t("Önceki Kapanış", "Prev Close"), value: MarketFormatting.formatPrice(quote.previousClose, currency: quote.currency))
                    statChip(title: appState.t("Gün En Yüksek", "Day High"), value: quote.dayHigh.map { MarketFormatting.formatPrice($0, currency: quote.currency) } ?? "—")
                    statChip(title: appState.t("Gün En Düşük", "Day Low"), value: quote.dayLow.map { MarketFormatting.formatPrice($0, currency: quote.currency) } ?? "—")
                }
                .padding(.horizontal, sidePadding)
            }

            HStack(spacing: 8) {
                Button {
                    appState.pinSymbol(symbol)
                    appState.settings.compactMode = .pinnedAsset
                } label: {
                    Label(isPinned ? appState.t("Ada'da Sabitli", "Pinned") : appState.t("Ada'ya Sabitle", "Pin to Island"), systemImage: isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(isPinned ? IslandPalette.gold.opacity(0.22) : Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                        .foregroundColor(isPinned ? IslandPalette.gold : .white)
                }
                .buttonStyle(.plain)

                Button {
                    appState.collapseIsland()
                    appState.openManagement(section: .alerts)
                } label: {
                    Label(appState.t("Alarm Kur", "Set Alert"), systemImage: "bell.badge")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
                        .foregroundColor(.white)
                }
                .buttonStyle(.plain)

                Button {
                    appState.collapseIsland()
                    appState.openManagement(section: .portfolio)
                } label: {
                    Label(appState.t("Portföye Ekle", "Add to Portfolio"), systemImage: "plus.circle")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(IslandPalette.accent.opacity(0.85), in: RoundedRectangle(cornerRadius: 8))
                        .foregroundColor(.white)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, sidePadding)

            Spacer(minLength: 0)
        }
    }

    private func statChip(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(IslandPalette.subtleText)
            Text(value)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    // MARK: - Alerts Tab

    private var alertsTabView: some View {
        VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(appState.t("Fiyat & Hareket Alarmları", "Price & Move Alerts"))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Text(
                        appState.settings.autoMoveAlertPercent > 0
                            ? appState.t(
                                "Otomatik sert hareket eşiği: ±%\(String(format: "%.1f", appState.settings.autoMoveAlertPercent))",
                                "Auto sharp-move threshold: ±\(String(format: "%.1f", appState.settings.autoMoveAlertPercent))%"
                            )
                            : appState.t("Otomatik sert hareket uyarısı kapalı", "Auto sharp-move alerts off")
                    )
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(IslandPalette.subtleText)
                }

                Spacer()

                Button {
                    appState.collapseIsland()
                    appState.openManagement(section: .alerts)
                } label: {
                    Label(appState.t("Yeni", "New"), systemImage: "plus")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(IslandPalette.accent.opacity(0.85), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, sidePadding)
            .padding(.top, 9)

            if appState.alerts.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "bell.badge")
                        .font(.system(size: 24))
                        .foregroundColor(.white.opacity(0.35))
                    Text(appState.t("Henüz özel fiyat alarmı yok", "No custom price alerts yet"))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                    Text(appState.t("Hedef fiyat veya günlük % değişim alarmı eklediğinde Dinamik Ada canlı uyarı verir.", "Add a price target or daily % move alert to get live Dynamic Island banners."))
                        .font(.system(size: 10.5))
                        .foregroundColor(IslandPalette.subtleText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 5) {
                        ForEach(appState.alerts) { alert in
                            HStack(spacing: 10) {
                                Text(alert.condition.shortBadge)
                                    .font(.system(size: 11, weight: .bold, design: .rounded))
                                    .foregroundColor(IslandPalette.gold)
                                    .frame(width: 28, height: 24)
                                    .background(IslandPalette.gold.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(alert.displaySymbol)
                                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                    let targetText = alert.condition.isPercentage
                                        ? "%\(String(format: "%.1f", alert.threshold))"
                                        : MarketFormatting.formatPrice(alert.threshold, currency: appState.displayName(for: alert.symbol).currency)
                                    Text("\(alert.condition.title) · \(targetText)")
                                        .font(.system(size: 10))
                                        .foregroundColor(IslandPalette.subtleText)
                                        .lineLimit(1)
                                }

                                Spacer()

                                Toggle("", isOn: Binding(
                                    get: { alert.isEnabled },
                                    set: { _ in appState.toggleAlert(id: alert.id) }
                                ))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.mini)

                                Button {
                                    appState.deleteAlert(id: alert.id)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 10.5))
                                        .foregroundColor(.white.opacity(0.45))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                        }
                    }
                    .padding(.horizontal, sidePadding)
                    .padding(.bottom, 8)
                }
            }
        }
    }

    // MARK: - Footer Bar

    private var footerBar: some View {
        HStack(spacing: 10) {
            if let usd = appState.quotes[PopularSymbols.usdTrySymbol] {
                HStack(spacing: 4) {
                    Text("USD/TRY")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(IslandPalette.subtleText)
                    Text(MarketFormatting.formatPrice(usd.price, currency: .try))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white.opacity(0.9))
                }
            }

            if appState.isUsingDelayedData {
                Button {
                    appState.collapseIsland()
                    appState.openManagement(section: .settings)
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "clock.fill")
                            .font(.system(size: 7.5))
                        Text(appState.t("~15dk Gecikmeli · API Ekle", "~15m Delayed · Add API"))
                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(IslandPalette.gold)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(IslandPalette.gold.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)
                .help(appState.t("Ücretsiz Yahoo Finance verileri bazı borsalarda 15 dk gecikmeli olabilir. Canlı API eklemek için tıkla.", "Free Yahoo Finance quotes may be delayed by ~15 min. Click to add a real-time API key."))
            } else {
                HStack(spacing: 3) {
                    Circle()
                        .fill(IslandPalette.positive)
                        .frame(width: 5, height: 5)
                    Text(appState.settings.dataProvider.shortBadge(in: appState.lang))
                        .font(.system(size: 8.5, weight: .bold, design: .rounded))
                        .foregroundColor(IslandPalette.positive)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(IslandPalette.positive.opacity(0.14), in: Capsule())
            }

            if let msg = appState.statusMessage, !appState.settings.simulationMode {
                Text(msg)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundColor(IslandPalette.gold)
                    .lineLimit(1)
            }

            Spacer()

            if let updated = appState.lastUpdated {
                Text("\(appState.t("Güncel", "Updated")): \(updated.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 9.5, weight: .medium))
                    .monospacedDigit()
                    .foregroundColor(IslandPalette.subtleText)
            }
        }
    }
}

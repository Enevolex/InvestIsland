import AppKit
import BorsaIslandCore
import Foundation
import SwiftUI

public enum IslandPresentationState: Equatable {
    case compact
    case expanded
    case liveAlert(TriggeredAlert)
    case liveNews(MarketNewsItem)

    public var isExpanded: Bool {
        if case .expanded = self { return true }
        return false
    }

    public var isAlert: Bool {
        if case .liveAlert = self { return true }
        return false
    }

    public var isNews: Bool {
        if case .liveNews = self { return true }
        return false
    }

    public var isBanner: Bool {
        isAlert || isNews
    }
}

public enum IslandTab: String, CaseIterable, Identifiable {
    case portfolio
    case watchlist
    case news
    case alerts

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .portfolio: return lang.text("Portföy", "Portfolio")
        case .watchlist: return lang.text("Takip", "Watchlist")
        case .news: return lang.text("Haberler", "News")
        case .alerts: return lang.text("Alarmlar", "Alerts")
        }
    }

    public var systemImage: String {
        switch self {
        case .portfolio: return "briefcase.fill"
        case .watchlist: return "chart.xyaxis.line"
        case .news: return "newspaper.fill"
        case .alerts: return "bell.badge.fill"
        }
    }
}

public enum ManagementSection: String, CaseIterable, Identifiable {
    case portfolio
    case markets
    case alerts
    case settings

    public var id: String { rawValue }

    public var title: String { title(in: .turkish) }

    public func title(in lang: ResolvedLanguage) -> String {
        switch self {
        case .portfolio: return lang.text("Portföy", "Portfolio")
        case .markets: return lang.text("Piyasalar & Takip", "Markets & Watchlist")
        case .alerts: return lang.text("Alarmlar", "Alerts")
        case .settings: return lang.text("Ada & Haber Ayarları", "Island & News Settings")
        }
    }

    public var systemImage: String {
        switch self {
        case .portfolio: return "briefcase.fill"
        case .markets: return "magnifyingglass"
        case .alerts: return "bell.badge.fill"
        case .settings: return "slider.horizontal.3"
        }
    }
}

@MainActor
public final class AppState: ObservableObject {
    @Published public var watchlist: [WatchlistItem]
    @Published public var portfolio: [PortfolioPosition]
    @Published public var alerts: [PriceAlert]
    @Published public var settings: AppSettings {
        didSet {
            storage.saveSettings(settings)
            if oldValue.refreshIntervalSeconds != settings.refreshIntervalSeconds
                || oldValue.simulationMode != settings.simulationMode {
                restartRefreshTimer()
            }
            if oldValue.tickerRotationSeconds != settings.tickerRotationSeconds {
                restartTickerTimer()
            }
            if oldValue.compactMode != settings.compactMode {
                tickerIndex = 0
                if settings.compactMode == .popularMarkets {
                    Task { await refreshMarketData() }
                }
            }
            if oldValue.newsNotificationsEnabled != settings.newsNotificationsEnabled
                || oldValue.newsScope != settings.newsScope
                || oldValue.newsFilterKeywords != settings.newsFilterKeywords
                || oldValue.enabledNewsSources != settings.enabledNewsSources {
                restartNewsTimer()
                Task { await refreshNews(notifyNewImportant: false) }
            }
            if oldValue.dataProvider != settings.dataProvider
                || oldValue.apiKey != settings.apiKey {
                Task { await refreshMarketData() }
            }
            if oldValue.displayStyle != settings.displayStyle
                || oldValue.preferredScreenName != settings.preferredScreenName
                || oldValue.isIslandVisible != settings.isIslandVisible
                || oldValue.compactMode != settings.compactMode
                || oldValue.listTransitionStyle != settings.listTransitionStyle
                || oldValue.compactWidthOffset != settings.compactWidthOffset {
                onLayoutPreferenceChanged?()
            }
        }
    }

    @Published public var quotes: [String: MarketQuote] = [:]
    @Published public var newsItems: [MarketNewsItem] = []
    @Published public var isRefreshingNews: Bool = false

    @Published public var islandState: IslandPresentationState = .compact {
        didSet { onIslandStateChanged?(islandState) }
    }
    @Published public var selectedTab: IslandTab = .portfolio
    @Published public var selectedCategoryFilter: MarketCategory? = nil
    @Published public var detailSymbol: String? = nil
    @Published public var detailRange: ChartRange = .day
    @Published public var detailSparkline: [Double] = []
    @Published public var isLoadingDetailChart: Bool = false

    @Published public var tickerIndex: Int = 0
    @Published public var isRefreshing: Bool = false
    @Published public var lastUpdated: Date? = nil
    @Published public var statusMessage: String? = nil
    @Published public var managementSection: ManagementSection = .portfolio

    public var onIslandStateChanged: ((IslandPresentationState) -> Void)?
    public var onLayoutPreferenceChanged: (() -> Void)?
    public var onOpenManagementWindow: ((ManagementSection) -> Void)?
    public var onOpenOnboardingWindow: (() -> Void)?

    private let storage: StorageService
    private let financeService: YahooFinanceService
    private let newsService: MarketNewsService
    private var refreshTimer: Timer?
    private var tickerTimer: Timer?
    private var newsTimer: Timer?
    private var bannerDismissTask: Task<Void, Never>?
    private var notifiedAutoMoves: Set<String> = []
    private var seenNewsIds: Set<String> = []
    private var hasSeededInitialNews = false
    private var lastNewsNotificationAt: Date? = nil
    private var pendingAlertQueue: [TriggeredAlert] = []
    private var pendingNewsQueue: [MarketNewsItem] = []

    public init(
        storage: StorageService = StorageService(),
        financeService: YahooFinanceService = YahooFinanceService(),
        newsService: MarketNewsService = MarketNewsService()
    ) {
        self.storage = storage
        self.financeService = financeService
        self.newsService = newsService

        let loaded = storage.loadAll()
        self.watchlist = loaded.watchlist
        self.portfolio = loaded.portfolio
        self.alerts = loaded.alerts
        self.settings = loaded.settings

        startTimers()
        Task {
            await refreshMarketData()
            await refreshNews(notifyNewImportant: false)
        }
    }

    // MARK: - Computed Properties

    public var lang: ResolvedLanguage {
        settings.language.resolved
    }

    public func t(_ tr: String, _ en: String) -> String {
        lang.text(tr, en)
    }

    public var isUsingDelayedData: Bool {
        guard !settings.simulationMode else { return false }
        return settings.dataProvider == .yahooFree || settings.apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var dataProviderStatusText: String {
        if isUsingDelayedData {
            return lang.text("~15dk Gecikmeli", "~15m Delayed")
        }
        return settings.dataProvider.shortBadge(in: lang)
    }

    public func toggleNewsSource(_ source: NewsSource) {
        if settings.enabledNewsSources.contains(source) {
            if settings.enabledNewsSources.count > 1 {
                settings.enabledNewsSources.removeAll { $0 == source }
            }
        } else {
            settings.enabledNewsSources.append(source)
        }
    }

    public func testAPIConnection() async -> (success: Bool, message: String) {
        await financeService.testAPIConnection(
            provider: settings.dataProvider,
            apiKey: settings.apiKey
        )
    }

    public var exchangeRates: ExchangeRates {
        ExchangeRates(
            usdTry: quotes[PopularSymbols.usdTrySymbol]?.price ?? 36.0,
            eurTry: quotes[PopularSymbols.eurTrySymbol]?.price ?? 39.0
        )
    }

    public var portfolioSummary: PortfolioSummary {
        PortfolioCalculator.calculate(
            positions: portfolio,
            quotes: quotes,
            baseCurrency: settings.baseCurrency,
            rates: exchangeRates
        )
    }

    public var activeListItems: [WatchlistItem] {
        switch settings.compactMode {
        case .popularMarkets:
            return PopularSymbols.featuredPopular
        default:
            return watchlist.isEmpty ? PopularSymbols.starterWatchlist : watchlist
        }
    }

    public var allTrackedSymbols: [String] {
        var set = Set(watchlist.map(\.symbol))
        for pos in portfolio { set.insert(pos.symbol) }
        for alert in alerts where alert.isEnabled { set.insert(alert.symbol) }
        if let pinned = settings.pinnedSymbol { set.insert(pinned) }
        if settings.compactMode == .popularMarkets {
            for pop in PopularSymbols.featuredPopular { set.insert(pop.symbol) }
        }
        return Array(set)
    }

    public var pinnedItem: WatchlistItem? {
        if let pinned = settings.pinnedSymbol,
           let match = watchlist.first(where: { $0.symbol == pinned }) ?? PopularSymbols.all.first(where: { $0.symbol == pinned }) {
            return match
        }
        return watchlist.first
    }

    public var currentRotatingItem: WatchlistItem? {
        let list = activeListItems
        guard !list.isEmpty else { return nil }
        return list[tickerIndex % list.count]
    }

    public var currentTopMover: (item: WatchlistItem, quote: MarketQuote)? {
        TopMoverSelector.selectTopMover(
            from: activeListItems,
            quotes: quotes,
            direction: settings.topMoverDirection
        )
    }

    public var filteredWatchlist: [WatchlistItem] {
        guard let filter = selectedCategoryFilter else { return watchlist }
        return watchlist.filter { $0.category == filter }
    }

    // MARK: - Timers

    private func startTimers() {
        restartRefreshTimer()
        restartTickerTimer()
        restartNewsTimer()
    }

    private func restartRefreshTimer() {
        refreshTimer?.invalidate()
        let interval: TimeInterval = settings.simulationMode
            ? 2.5
            : TimeInterval(max(10, settings.refreshIntervalSeconds))

        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshMarketData()
            }
        }
    }

    private func restartTickerTimer() {
        tickerTimer?.invalidate()
        let interval = TimeInterval(max(2, settings.tickerRotationSeconds))
        tickerTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let count = self.activeListItems.count
                guard count > 1 else { return }
                withAnimation(.easeInOut(duration: 0.45)) {
                    self.tickerIndex = (self.tickerIndex + 1) % count
                }
            }
        }
    }

    private func restartNewsTimer() {
        newsTimer?.invalidate()
        guard settings.newsNotificationsEnabled else { return }
        newsTimer = Timer.scheduledTimer(withTimeInterval: 180, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                await self?.refreshNews(notifyNewImportant: true)
            }
        }
    }

    // MARK: - Market Refresh & Charts

    public func refreshMarketData() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let symbols = allTrackedSymbols
        if settings.simulationMode {
            let simulated = MarketSimulationEngine.nextTick(symbols: symbols, previousQuotes: quotes)
            withAnimation(.easeInOut(duration: 0.25)) {
                quotes = simulated
                lastUpdated = Date()
                statusMessage = "Simülasyon aktif"
            }
            if newsItems.isEmpty {
                newsItems = MarketNewsService.sampleNewsFeed()
            }
            evaluateAlerts()
            return
        }

        let fetched = await financeService.fetchQuotes(
            symbols: symbols,
            provider: settings.dataProvider,
            apiKey: settings.apiKey
        )
        if !fetched.isEmpty {
            withAnimation(.easeInOut(duration: 0.25)) {
                for (symbol, quote) in fetched {
                    quotes[symbol] = quote
                }
                lastUpdated = Date()
                statusMessage = nil
            }
            evaluateAlerts()
        } else if quotes.isEmpty {
            statusMessage = "Çevrimdışı — canlı veri bekleniyor"
        } else {
            statusMessage = "Bağlantı yenilenemedi"
        }
    }

    public func refreshNews(notifyNewImportant: Bool) async {
        guard !isRefreshingNews else { return }
        isRefreshingNews = true
        defer { isRefreshingNews = false }

        if settings.simulationMode {
            let sample = MarketNewsService.sampleNewsFeed()
            newsItems = sample
            return
        }

        let trackedNames = Array(Set(watchlist.map(\.name) + portfolio.map(\.name)))
        let fetched = await newsService.fetchNews(
            symbols: allTrackedSymbols,
            assetNames: trackedNames,
            customKeywords: settings.newsFilterKeywords,
            scope: settings.newsScope,
            sources: settings.enabledNewsSources
        )
        guard !fetched.isEmpty else {
            return
        }

        newsItems = fetched

        if !hasSeededInitialNews {
            for item in fetched { seenNewsIds.insert(item.id) }
            hasSeededInitialNews = true
            return
        }

        guard notifyNewImportant, settings.newsNotificationsEnabled else {
            for item in fetched { seenNewsIds.insert(item.id) }
            return
        }

        let now = Date()
        var candidates: [MarketNewsItem] = []
        for item in fetched where !seenNewsIds.contains(item.id) {
            seenNewsIds.insert(item.id)
            if MarketNewsService.shouldNotify(item: item, scope: settings.newsScope, now: now) {
                candidates.append(item)
            }
        }

        // Anti-spam cooldown: at most 1 highest-priority relevant news notification every 10 minutes
        let cooldownElapsed = lastNewsNotificationAt.map { now.timeIntervalSince($0) >= 600 } ?? true
        if cooldownElapsed,
           let best = candidates.sorted(by: { lhs, rhs in
               if lhs.isPersonalizedMatch != rhs.isPersonalizedMatch { return lhs.isPersonalizedMatch }
               return lhs.publishedAt > rhs.publishedAt
           }).first {
            lastNewsNotificationAt = now
            enqueueLiveNews(best)
        }
    }

    public func openDetail(for symbol: String) {
        detailSymbol = symbol
        detailRange = .day
        detailSparkline = quotes[symbol]?.sparkline ?? []
        if detailSparkline.isEmpty || !settings.simulationMode {
            Task { await loadDetailChart(symbol: symbol, range: .day) }
        }
    }

    public func closeDetail() {
        detailSymbol = nil
    }

    public func selectDetailRange(_ range: ChartRange) {
        guard let symbol = detailSymbol else { return }
        detailRange = range
        Task { await loadDetailChart(symbol: symbol, range: range) }
    }

    private func loadDetailChart(symbol: String, range: ChartRange) async {
        if settings.simulationMode {
            detailSparkline = quotes[symbol]?.sparkline ?? []
            return
        }
        isLoadingDetailChart = true
        defer { isLoadingDetailChart = false }
        if let series = try? await financeService.fetchSparkline(symbol: symbol, range: range), !series.isEmpty {
            detailSparkline = series
        } else {
            detailSparkline = quotes[symbol]?.sparkline ?? []
        }
    }

    public func searchSymbols(query: String) async -> [SymbolSearchResult] {
        await financeService.searchSymbols(query: query)
    }

    // MARK: - Island Presentation

    public func expandIsland(tab: IslandTab? = nil) {
        if let tab { selectedTab = tab }
        bannerDismissTask?.cancel()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.78, blendDuration: 0.12)) {
            islandState = .expanded
        }
    }

    public func collapseIsland() {
        detailSymbol = nil
        withAnimation(.spring(response: 0.36, dampingFraction: 0.85, blendDuration: 0.10)) {
            islandState = .compact
        }
    }

    public func toggleIslandExpansion() {
        if islandState.isExpanded {
            collapseIsland()
        } else {
            expandIsland()
        }
    }

    public func cycleCompactMode() {
        let modes = CompactDisplayMode.allCases
        if let idx = modes.firstIndex(of: settings.compactMode) {
            settings.compactMode = modes[(idx + 1) % modes.count]
        }
    }

    public func openManagement(section: ManagementSection = .portfolio) {
        managementSection = section
        onOpenManagementWindow?(section)
    }

    public func openOnboarding() {
        onOpenOnboardingWindow?()
    }

    public func completeOnboarding() {
        settings.hasCompletedOnboarding = true
    }

    // MARK: - Alerts & Live News Banners

    private func evaluateAlerts() {
        var trackedNames: [String: String] = [:]
        for item in watchlist { trackedNames[item.symbol] = item.displaySymbol }
        for pos in portfolio { trackedNames[pos.symbol] = pos.displaySymbol }

        let evaluation = AlertEngine.evaluate(
            alerts: alerts,
            quotes: quotes,
            autoMoveThresholdPercent: settings.autoMoveAlertPercent,
            trackedSymbols: trackedNames,
            alreadyNotifiedAutoMoves: notifiedAutoMoves
        )

        if evaluation.result.updatedAlerts != alerts {
            alerts = evaluation.result.updatedAlerts
            storage.saveAlerts(alerts)
        }
        notifiedAutoMoves = evaluation.newAutoMoveKeys

        for triggered in evaluation.result.triggered {
            enqueueLiveAlert(triggered)
        }
    }

    public func triggerSampleAlert() {
        let symbol = pinnedItem?.symbol ?? "THYAO.IS"
        let display = pinnedItem?.displaySymbol ?? "THYAO"
        let quote = quotes[symbol]
        let price = quote?.price ?? 318.50
        let currency = quote?.currency ?? .try
        let pct = quote?.changePercent ?? 3.45

        let sample = TriggeredAlert(
            symbol: symbol,
            displaySymbol: display,
            title: "\(display) Fiyat Alarmı",
            message: "Hedef seviyeye ulaşıldı — Dinamik Ada canlı bildirimi",
            isPositive: pct >= 0,
            price: price,
            changePercent: pct == 0 ? 3.45 : pct,
            currency: currency
        )
        presentLiveAlert(sample)
    }

    public func triggerSampleNews() {
        let pool = newsItems.isEmpty ? MarketNewsService.sampleNewsFeed() : newsItems
        let item = pool.randomElement() ?? MarketNewsService.sampleNewsFeed()[0]
        presentLiveNews(item)
    }

    private func enqueueLiveAlert(_ alert: TriggeredAlert) {
        if islandState.isBanner {
            pendingAlertQueue.append(alert)
        } else {
            presentLiveAlert(alert)
        }
    }

    private func enqueueLiveNews(_ news: MarketNewsItem) {
        if islandState.isBanner {
            pendingNewsQueue.append(news)
        } else {
            presentLiveNews(news)
        }
    }

    private func presentLiveAlert(_ alert: TriggeredAlert) {
        bannerDismissTask?.cancel()
        if settings.alertSoundEnabled {
            NSSound(named: NSSound.Name("Glass"))?.play()
        }

        withAnimation(.spring(response: 0.40, dampingFraction: 0.72, blendDuration: 0.12)) {
            islandState = .liveAlert(alert)
        }

        scheduleBannerDismiss(seconds: 5.5)
    }

    private func presentLiveNews(_ news: MarketNewsItem) {
        bannerDismissTask?.cancel()
        if settings.alertSoundEnabled {
            NSSound(named: NSSound.Name("Pop"))?.play()
        }

        withAnimation(.spring(response: 0.40, dampingFraction: 0.72, blendDuration: 0.12)) {
            islandState = .liveNews(news)
        }

        scheduleBannerDismiss(seconds: 6.5)
    }

    private func scheduleBannerDismiss(seconds: Double) {
        bannerDismissTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled, let self else { return }
            self.advanceOrCollapseBanner()
        }
    }

    public func dismissLiveBanner() {
        bannerDismissTask?.cancel()
        advanceOrCollapseBanner()
    }

    private func advanceOrCollapseBanner() {
        if !pendingAlertQueue.isEmpty {
            let next = pendingAlertQueue.removeFirst()
            presentLiveAlert(next)
        } else if !pendingNewsQueue.isEmpty {
            let next = pendingNewsQueue.removeFirst()
            presentLiveNews(next)
        } else if islandState.isBanner {
            collapseIsland()
        }
    }

    public func openNewsLink(_ item: MarketNewsItem) {
        if let url = URL(string: item.link) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Watchlist CRUD

    public func isInWatchlist(_ symbol: String) -> Bool {
        watchlist.contains { $0.symbol.caseInsensitiveCompare(symbol) == .orderedSame }
    }

    public func addToWatchlist(_ item: WatchlistItem) {
        guard !isInWatchlist(item.symbol) else { return }
        watchlist.append(item)
        storage.saveWatchlist(watchlist)
        Task { await refreshMarketData() }
    }

    public func removeFromWatchlist(symbol: String) {
        watchlist.removeAll { $0.symbol == symbol }
        if settings.pinnedSymbol == symbol {
            settings.pinnedSymbol = watchlist.first?.symbol
        }
        storage.saveWatchlist(watchlist)
    }

    public func pinSymbol(_ symbol: String) {
        settings.pinnedSymbol = symbol
        if settings.compactMode == .minimal {
            settings.compactMode = .pinnedAsset
        }
    }

    // MARK: - Portfolio CRUD

    public func addPosition(_ position: PortfolioPosition) {
        portfolio.append(position)
        storage.savePortfolio(portfolio)
        Task { await refreshMarketData() }
    }

    public func updatePosition(_ position: PortfolioPosition) {
        if let idx = portfolio.firstIndex(where: { $0.id == position.id }) {
            portfolio[idx] = position
            storage.savePortfolio(portfolio)
            Task { await refreshMarketData() }
        }
    }

    public func deletePosition(id: UUID) {
        portfolio.removeAll { $0.id == id }
        storage.savePortfolio(portfolio)
    }

    public func loadSamplePortfolio() {
        portfolio = PopularSymbols.samplePortfolio
        storage.savePortfolio(portfolio)
        Task { await refreshMarketData() }
    }

    public func clearPortfolio() {
        portfolio = []
        storage.savePortfolio(portfolio)
    }

    // MARK: - Alert CRUD

    public func addAlert(_ alert: PriceAlert) {
        alerts.append(alert)
        storage.saveAlerts(alerts)
        Task { await refreshMarketData() }
    }

    public func toggleAlert(id: UUID) {
        if let idx = alerts.firstIndex(where: { $0.id == id }) {
            alerts[idx].isEnabled.toggle()
            if alerts[idx].isEnabled {
                alerts[idx].lastTriggeredAt = nil
            }
            storage.saveAlerts(alerts)
        }
    }

    public func deleteAlert(id: UUID) {
        alerts.removeAll { $0.id == id }
        storage.saveAlerts(alerts)
    }

    public func displayName(for symbol: String) -> (displaySymbol: String, name: String, category: MarketCategory, currency: AssetCurrency) {
        if let w = watchlist.first(where: { $0.symbol == symbol }) {
            return (w.displaySymbol, w.name, w.category, w.currency)
        }
        if let p = portfolio.first(where: { $0.symbol == symbol }) {
            return (p.displaySymbol, p.name, p.category, p.currency)
        }
        if let pop = PopularSymbols.all.first(where: { $0.symbol == symbol }) {
            return (pop.displaySymbol, pop.name, pop.category, pop.currency)
        }
        let cat = PopularSymbols.inferCategory(symbol: symbol)
        return (PopularSymbols.cleanDisplaySymbol(for: symbol), symbol, cat, cat == .bist ? .try : .usd)
    }
}

import Foundation

public struct PersistedAppData: Sendable {
    public var watchlist: [WatchlistItem]
    public var portfolio: [PortfolioPosition]
    public var alerts: [PriceAlert]
    public var settings: AppSettings

    public init(
        watchlist: [WatchlistItem],
        portfolio: [PortfolioPosition],
        alerts: [PriceAlert],
        settings: AppSettings
    ) {
        self.watchlist = watchlist
        self.portfolio = portfolio
        self.alerts = alerts
        self.settings = settings
    }
}

public final class StorageService: Sendable {
    public let baseDirectory: URL

    public init(baseDirectory: URL? = nil) {
        if let custom = baseDirectory {
            self.baseDirectory = custom
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".investisland")
            let target = appSupport.appendingPathComponent("InvestIsland", isDirectory: true)
            let legacy = appSupport.appendingPathComponent("BorsaIsland", isDirectory: true)

            // Seamlessly migrate legacy BorsaIsland user files on first InvestIsland launch
            if !FileManager.default.fileExists(atPath: target.path),
               FileManager.default.fileExists(atPath: legacy.path) {
                try? FileManager.default.copyItem(at: legacy, to: target)
            }
            self.baseDirectory = target
        }
    }

    private var watchlistURL: URL { baseDirectory.appendingPathComponent("watchlist.json") }
    private var portfolioURL: URL { baseDirectory.appendingPathComponent("portfolio.json") }
    private var alertsURL: URL { baseDirectory.appendingPathComponent("alerts.json") }
    private var settingsURL: URL { baseDirectory.appendingPathComponent("settings.json") }

    private func ensureDirectory() {
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public func loadAll() -> PersistedAppData {
        ensureDirectory()
        let watchlist: [WatchlistItem] = load(from: watchlistURL) ?? PopularSymbols.starterWatchlist
        let portfolio: [PortfolioPosition] = load(from: portfolioURL) ?? []
        let alerts: [PriceAlert] = load(from: alertsURL) ?? []
        var settings: AppSettings = load(from: settingsURL) ?? AppSettings()
        settings.simulationMode = false
        return PersistedAppData(
            watchlist: watchlist,
            portfolio: portfolio,
            alerts: alerts,
            settings: settings
        )
    }

    public func saveWatchlist(_ items: [WatchlistItem]) {
        save(items, to: watchlistURL)
    }

    public func savePortfolio(_ positions: [PortfolioPosition]) {
        save(positions, to: portfolioURL)
    }

    public func saveAlerts(_ alerts: [PriceAlert]) {
        save(alerts, to: alertsURL)
    }

    public func saveSettings(_ settings: AppSettings) {
        save(settings, to: settingsURL)
    }

    private func load<T: Decodable>(from url: URL) -> T? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? makeDecoder().decode(T.self, from: data)
    }

    private func save<T: Encodable>(_ value: T, to url: URL) {
        ensureDirectory()
        guard let data = try? makeEncoder().encode(value) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

import AppKit
import BorsaIslandCore
import Foundation

@MainActor
public final class MenuBarController: NSObject, NSMenuDelegate {
    private let appState: AppState
    private let statusItem: NSStatusItem
    private let menu: NSMenu

    public init(appState: AppState) {
        self.appState = appState
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        self.menu = NSMenu()
        super.init()

        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "chart.line.uptrend.xyaxis",
                accessibilityDescription: "InvestIsland"
            )
            button.image?.isTemplate = true
            button.toolTip = "InvestIsland — Dinamik Ada Borsa Takip"
        }

        menu.delegate = self
        statusItem.menu = menu
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let header = NSMenuItem(title: "InvestIsland · \(appState.dataProviderStatusText)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        let summary = appState.portfolioSummary
        let valueText = appState.settings.privacyMode
            ? MarketFormatting.maskedCurrency(summary.baseCurrency)
            : MarketFormatting.formatPrice(summary.totalValue, currency: summary.baseCurrency)
        let summaryItem = NSMenuItem(
            title: "Portföy: \(valueText) (\(MarketFormatting.formatPercent(summary.dailyPnLPercent)))",
            action: nil,
            keyEquivalent: ""
        )
        summaryItem.isEnabled = false
        menu.addItem(summaryItem)
        menu.addItem(.separator())

        let wizardItem = NSMenuItem(
            title: "Mod & Gösterim Sihirbazı...",
            action: #selector(openWizardAction),
            keyEquivalent: "m"
        )
        wizardItem.target = self
        menu.addItem(wizardItem)

        let toggleExpand = NSMenuItem(
            title: appState.islandState.isExpanded ? "Ada'yı Daralt" : "Ada'yı Genişlet",
            action: #selector(toggleExpandAction),
            keyEquivalent: ""
        )
        toggleExpand.target = self
        menu.addItem(toggleExpand)

        let visibilityItem = NSMenuItem(
            title: appState.settings.isIslandVisible ? "Ada'yı Gizle" : "Ada'yı Göster",
            action: #selector(toggleVisibilityAction),
            keyEquivalent: ""
        )
        visibilityItem.target = self
        menu.addItem(visibilityItem)

        menu.addItem(.separator())

        // Compact Mode submenu
        let compactMenuItem = NSMenuItem(title: "Gösterim Modu", action: nil, keyEquivalent: "")
        let compactSubmenu = NSMenu()
        for mode in CompactDisplayMode.allCases {
            let item = NSMenuItem(title: mode.title, action: #selector(selectCompactMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = appState.settings.compactMode == mode ? .on : .off
            compactSubmenu.addItem(item)
        }
        compactMenuItem.submenu = compactSubmenu
        menu.addItem(compactMenuItem)

        // List Flow Style submenu (Fade / Marquee / Top Mover)
        let listStyleMenuItem = NSMenuItem(title: "Liste Akış Stili", action: nil, keyEquivalent: "")
        let listStyleSubmenu = NSMenu()
        for style in ListTransitionStyle.allCases {
            let item = NSMenuItem(title: style.title, action: #selector(selectListStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style.rawValue
            item.state = appState.settings.listTransitionStyle == style ? .on : .off
            listStyleSubmenu.addItem(item)
        }
        listStyleSubmenu.addItem(.separator())
        for dir in TopMoverDirection.allCases {
            let item = NSMenuItem(title: "Top Mover: \(dir.title)", action: #selector(selectTopMoverDirection(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = dir.rawValue
            item.state = appState.settings.topMoverDirection == dir ? .on : .off
            listStyleSubmenu.addItem(item)
        }
        listStyleMenuItem.submenu = listStyleSubmenu
        menu.addItem(listStyleMenuItem)

        // Style submenu
        let styleMenuItem = NSMenuItem(title: "Görünüm Stili", action: nil, keyEquivalent: "")
        let styleSubmenu = NSMenu()
        for style in IslandDisplayStyle.allCases {
            let item = NSMenuItem(title: style.title, action: #selector(selectDisplayStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style.rawValue
            item.state = appState.settings.displayStyle == style ? .on : .off
            styleSubmenu.addItem(item)
        }
        styleMenuItem.submenu = styleSubmenu
        menu.addItem(styleMenuItem)

        // Compact Width presets submenu
        let widthMenuItem = NSMenuItem(title: "Çentik / Ada Uzunluğu", action: nil, keyEquivalent: "")
        let widthSubmenu = NSMenu()
        let widthPresets: [(String, Double)] = [
            ("Dar (-20 pt)", -20),
            ("Normal (+20 pt)", 20),
            ("Geniş (+90 pt)", 90),
            ("Ekstra Geniş (+170 pt)", 170)
        ]
        for (title, val) in widthPresets {
            let item = NSMenuItem(title: title, action: #selector(selectCompactWidth(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = val
            item.state = abs(appState.settings.compactWidthOffset - val) < 15 ? .on : .off
            widthSubmenu.addItem(item)
        }
        widthMenuItem.submenu = widthSubmenu
        menu.addItem(widthMenuItem)

        // Screen selector submenu
        let screenMenuItem = NSMenuItem(title: "Ekran Seç", action: nil, keyEquivalent: "")
        let screenSubmenu = NSMenu()
        let autoScreen = NSMenuItem(title: "Otomatik", action: #selector(selectScreen(_:)), keyEquivalent: "")
        autoScreen.target = self
        autoScreen.representedObject = ""
        autoScreen.state = appState.settings.preferredScreenName == nil ? .on : .off
        screenSubmenu.addItem(autoScreen)
        for screen in NSScreen.screens {
            let item = NSMenuItem(title: screen.localizedName, action: #selector(selectScreen(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = screen.localizedName
            item.state = appState.settings.preferredScreenName == screen.localizedName ? .on : .off
            screenSubmenu.addItem(item)
        }
        screenMenuItem.submenu = screenSubmenu
        menu.addItem(screenMenuItem)

        menu.addItem(.separator())

        let newsToggle = NSMenuItem(
            title: "Önemli Haber Bildirimleri",
            action: #selector(toggleNewsNotificationsAction),
            keyEquivalent: ""
        )
        newsToggle.target = self
        newsToggle.state = appState.settings.newsNotificationsEnabled ? .on : .off
        menu.addItem(newsToggle)

        let newsSourcesMenu = NSMenuItem(title: "Haber Kaynakları", action: nil, keyEquivalent: "")
        let newsSourcesSubmenu = NSMenu()
        for source in NewsSource.allCases {
            let item = NSMenuItem(title: source.title, action: #selector(toggleNewsSource(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = source.rawValue
            item.state = appState.settings.enabledNewsSources.contains(source) ? .on : .off
            newsSourcesSubmenu.addItem(item)
        }
        newsSourcesMenu.submenu = newsSourcesSubmenu
        menu.addItem(newsSourcesMenu)

        let privacyItem = NSMenuItem(
            title: "Gizlilik Modu (Tutarları Gizle)",
            action: #selector(togglePrivacyAction),
            keyEquivalent: ""
        )
        privacyItem.target = self
        privacyItem.state = appState.settings.privacyMode ? .on : .off
        menu.addItem(privacyItem)

        menu.addItem(.separator())

        let manageItem = NSMenuItem(
            title: "Portföy & Ayarlar...",
            action: #selector(openManagementAction),
            keyEquivalent: ","
        )
        manageItem.target = self
        menu.addItem(manageItem)

        let refreshItem = NSMenuItem(
            title: "Verileri Şimdi Yenile",
            action: #selector(refreshAction),
            keyEquivalent: "r"
        )
        refreshItem.target = self
        menu.addItem(refreshItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "InvestIsland'dan Çık",
            action: #selector(quitAction),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func openWizardAction() {
        appState.openOnboarding()
    }

    @objc private func toggleExpandAction() {
        appState.toggleIslandExpansion()
    }

    @objc private func toggleVisibilityAction() {
        appState.settings.isIslandVisible.toggle()
    }

    @objc private func selectCompactMode(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let mode = CompactDisplayMode(rawValue: raw) {
            appState.settings.compactMode = mode
        }
    }

    @objc private func selectListStyle(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let style = ListTransitionStyle(rawValue: raw) {
            appState.settings.listTransitionStyle = style
            if !appState.settings.compactMode.usesListFlow {
                appState.settings.compactMode = .watchlist
            }
        }
    }

    @objc private func selectTopMoverDirection(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let dir = TopMoverDirection(rawValue: raw) {
            appState.settings.topMoverDirection = dir
            appState.settings.listTransitionStyle = .topMover
            if !appState.settings.compactMode.usesListFlow {
                appState.settings.compactMode = .watchlist
            }
        }
    }

    @objc private func selectDisplayStyle(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let style = IslandDisplayStyle(rawValue: raw) {
            appState.settings.displayStyle = style
        }
    }

    @objc private func selectCompactWidth(_ sender: NSMenuItem) {
        if let val = sender.representedObject as? Double {
            appState.settings.compactWidthOffset = val
        }
    }

    @objc private func selectScreen(_ sender: NSMenuItem) {
        if let name = sender.representedObject as? String {
            appState.settings.preferredScreenName = name.isEmpty ? nil : name
        }
    }

    @objc private func toggleNewsNotificationsAction() {
        appState.settings.newsNotificationsEnabled.toggle()
    }

    @objc private func toggleNewsSource(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let source = NewsSource(rawValue: raw) {
            appState.toggleNewsSource(source)
        }
    }

    @objc private func togglePrivacyAction() {
        appState.settings.privacyMode.toggle()
    }

    @objc private func openManagementAction() {
        appState.openManagement(section: .portfolio)
    }

    @objc private func refreshAction() {
        Task {
            await appState.refreshMarketData()
            await appState.refreshNews(notifyNewImportant: false)
        }
    }

    @objc private func quitAction() {
        NSApplication.shared.terminate(nil)
    }
}

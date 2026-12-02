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
            button.toolTip = "InvestIsland"
        }

        menu.delegate = self
        statusItem.menu = menu
    }

    public func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let lang = appState.lang
        func t(_ tr: String, _ en: String) -> String { lang.text(tr, en) }

        let header = NSMenuItem(title: "InvestIsland · \(appState.dataProviderStatusText)", action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)

        let summary = appState.portfolioSummary
        let valueText = appState.settings.privacyMode
            ? MarketFormatting.maskedCurrency(summary.baseCurrency)
            : MarketFormatting.formatPrice(summary.totalValue, currency: summary.baseCurrency)
        let summaryItem = NSMenuItem(
            title: "\(t("Portföy", "Portfolio")): \(valueText) (\(MarketFormatting.formatPercent(summary.dailyPnLPercent)))",
            action: nil,
            keyEquivalent: ""
        )
        summaryItem.isEnabled = false
        menu.addItem(summaryItem)
        menu.addItem(.separator())

        let wizardItem = NSMenuItem(
            title: t("Mod & Gösterim Sihirbazı...", "Setup & Mode Wizard..."),
            action: #selector(openWizardAction),
            keyEquivalent: "m"
        )
        wizardItem.target = self
        menu.addItem(wizardItem)

        let toggleExpand = NSMenuItem(
            title: appState.islandState.isExpanded ? t("Ada'yı Daralt", "Collapse Island") : t("Ada'yı Genişlet", "Expand Island"),
            action: #selector(toggleExpandAction),
            keyEquivalent: ""
        )
        toggleExpand.target = self
        menu.addItem(toggleExpand)

        let visibilityItem = NSMenuItem(
            title: appState.settings.isIslandVisible ? t("Ada'yı Gizle", "Hide Island") : t("Ada'yı Göster", "Show Island"),
            action: #selector(toggleVisibilityAction),
            keyEquivalent: ""
        )
        visibilityItem.target = self
        menu.addItem(visibilityItem)

        menu.addItem(.separator())

        // Display Mode submenu
        let compactMenuItem = NSMenuItem(title: t("Gösterim Modu", "Display Mode"), action: nil, keyEquivalent: "")
        let compactSubmenu = NSMenu()
        for mode in CompactDisplayMode.allCases {
            let item = NSMenuItem(title: mode.title(in: lang), action: #selector(selectCompactMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = appState.settings.compactMode == mode ? .on : .off
            compactSubmenu.addItem(item)
        }
        compactMenuItem.submenu = compactSubmenu
        menu.addItem(compactMenuItem)

        // List Flow Style submenu
        let listStyleMenuItem = NSMenuItem(title: t("Liste Akış Stili", "List Flow Style"), action: nil, keyEquivalent: "")
        let listStyleSubmenu = NSMenu()
        for style in ListTransitionStyle.allCases {
            let item = NSMenuItem(title: style.title(in: lang), action: #selector(selectListStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style.rawValue
            item.state = appState.settings.listTransitionStyle == style ? .on : .off
            listStyleSubmenu.addItem(item)
        }
        listStyleSubmenu.addItem(.separator())
        for dir in TopMoverDirection.allCases {
            let item = NSMenuItem(title: "Top Mover: \(dir.title(in: lang))", action: #selector(selectTopMoverDirection(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = dir.rawValue
            item.state = appState.settings.topMoverDirection == dir ? .on : .off
            listStyleSubmenu.addItem(item)
        }
        listStyleMenuItem.submenu = listStyleSubmenu
        menu.addItem(listStyleMenuItem)

        // Style submenu
        let styleMenuItem = NSMenuItem(title: t("Görünüm Stili", "Appearance Style"), action: nil, keyEquivalent: "")
        let styleSubmenu = NSMenu()
        for style in IslandDisplayStyle.allCases {
            let item = NSMenuItem(title: style.title(in: lang), action: #selector(selectDisplayStyle(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = style.rawValue
            item.state = appState.settings.displayStyle == style ? .on : .off
            styleSubmenu.addItem(item)
        }
        styleMenuItem.submenu = styleSubmenu
        menu.addItem(styleMenuItem)

        // Compact Width presets submenu
        let widthMenuItem = NSMenuItem(title: t("Çentik / Ada Uzunluğu", "Notch / Island Width"), action: nil, keyEquivalent: "")
        let widthSubmenu = NSMenu()
        let widthPresets: [(String, Double)] = [
            (t("Dar (-20 pt)", "Narrow (-20 pt)"), -20),
            (t("Normal (+20 pt)", "Normal (+20 pt)"), 20),
            (t("Geniş (+90 pt)", "Wide (+90 pt)"), 90),
            (t("Ekstra Geniş (+170 pt)", "Extra Wide (+170 pt)"), 170)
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
        let screenMenuItem = NSMenuItem(title: t("Ekran Seç", "Select Display"), action: nil, keyEquivalent: "")
        let screenSubmenu = NSMenu()
        let autoScreen = NSMenuItem(title: t("Otomatik", "Automatic"), action: #selector(selectScreen(_:)), keyEquivalent: "")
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

        // Language submenu
        let langMenuItem = NSMenuItem(title: t("Dil / Language", "Language / Dil"), action: nil, keyEquivalent: "")
        let langSubmenu = NSMenu()
        for option in AppLanguage.allCases {
            let item = NSMenuItem(title: option.displayName(in: lang), action: #selector(selectLanguage(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            item.state = appState.settings.language == option ? .on : .off
            langSubmenu.addItem(item)
        }
        langMenuItem.submenu = langSubmenu
        menu.addItem(langMenuItem)

        menu.addItem(.separator())

        let newsToggle = NSMenuItem(
            title: t("Önemli Haber Bildirimleri", "Breaking News Alerts"),
            action: #selector(toggleNewsNotificationsAction),
            keyEquivalent: ""
        )
        newsToggle.target = self
        newsToggle.state = appState.settings.newsNotificationsEnabled ? .on : .off
        menu.addItem(newsToggle)

        let newsSourcesMenu = NSMenuItem(title: t("Haber Kaynakları", "News Sources"), action: nil, keyEquivalent: "")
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
            title: t("Gizlilik Modu (Tutarları Gizle)", "Privacy Mode (Hide Balances)"),
            action: #selector(togglePrivacyAction),
            keyEquivalent: ""
        )
        privacyItem.target = self
        privacyItem.state = appState.settings.privacyMode ? .on : .off
        menu.addItem(privacyItem)

        menu.addItem(.separator())

        let manageItem = NSMenuItem(
            title: t("Portföy & Ayarlar...", "Portfolio & Settings..."),
            action: #selector(openManagementAction),
            keyEquivalent: ","
        )
        manageItem.target = self
        menu.addItem(manageItem)

        let refreshItem = NSMenuItem(
            title: t("Verileri Şimdi Yenile", "Refresh Data Now"),
            action: #selector(refreshAction),
            keyEquivalent: "r"
        )
        refreshItem.target = self
        menu.addItem(refreshItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: t("InvestIsland'dan Çık", "Quit InvestIsland"),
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

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let lang = AppLanguage(rawValue: raw) {
            appState.settings.language = lang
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

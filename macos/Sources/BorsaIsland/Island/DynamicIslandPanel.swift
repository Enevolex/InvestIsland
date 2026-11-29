import AppKit
import BorsaIslandCore
import SwiftUI

final class DynamicIslandPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        // Lock dark appearance & color space so fullscreen apps underneath NEVER re-tint the island
        appearance = NSAppearance(named: .darkAqua)
        colorSpace = .sRGB

        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        // Sit reliably above fullscreen apps, fullscreen browsers & fullscreen menu bars
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)) + 10)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        canHide = false
        isExcludedFromWindowsMenu = true
        isMovable = false
        isMovableByWindowBackground = false
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
    }
}

@MainActor
public final class DynamicIslandController {
    private let appState: AppState
    private var panel: DynamicIslandPanel?
    private var hostingView: NSHostingView<DynamicIslandRootView>?
    private var currentScreen: NSScreen
    private var currentMetrics: IslandMetrics

    private var globalMouseMonitor: Any?
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var mousePollTimer: Timer?

    private var hoverOpenWorkItem: DispatchWorkItem?
    private var hoverCloseWorkItem: DispatchWorkItem?
    private var isPointerInsideIsland = false

    public init(appState: AppState) {
        self.appState = appState
        let screen = IslandMetrics.targetScreen(preferredName: appState.settings.preferredScreenName)
        self.currentScreen = screen
        self.currentMetrics = IslandMetrics.resolve(for: screen, style: appState.settings.displayStyle)

        setupPanel()
        setupMonitors()
        setupObservers()
    }

    public func tearDown() {
        if let m = globalMouseMonitor { NSEvent.removeMonitor(m); globalMouseMonitor = nil }
        if let m = globalClickMonitor { NSEvent.removeMonitor(m); globalClickMonitor = nil }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m); localKeyMonitor = nil }
        mousePollTimer?.invalidate()
        mousePollTimer = nil
    }

    private func setupPanel() {
        let frame = panelFrame(for: currentScreen, metrics: currentMetrics)
        let panel = DynamicIslandPanel(contentRect: frame)
        let rootView = DynamicIslandRootView(appState: appState, metrics: currentMetrics)
        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = NSRect(origin: .zero, size: frame.size)
        hosting.autoresizingMask = [.width, .height]
        hosting.appearance = NSAppearance(named: .darkAqua)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting
        panel.ignoresMouseEvents = true

        self.panel = panel
        self.hostingView = hosting

        if appState.settings.isIslandVisible {
            panel.orderFrontRegardless()
        }
    }

    private func setupObservers() {
        appState.onLayoutPreferenceChanged = { [weak self] in
            self?.reconfigureLayout()
        }
        appState.onIslandStateChanged = { [weak self] _ in
            self?.updatePointerHitTesting(at: NSEvent.mouseLocation)
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reconfigureLayout()
            }
        }

        // Re-assert island visibility and dark appearance whenever switching into/out of fullscreen Spaces or apps
        let wsCenter = NSWorkspace.shared.notificationCenter
        wsCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reassertPanelAboveFullscreen()
            }
        }

        wsCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reassertPanelAboveFullscreen()
            }
        }
    }

    private func reassertPanelAboveFullscreen() {
        guard let panel, appState.settings.isIslandVisible else { return }
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)) + 10)
        panel.orderFrontRegardless()
    }

    private func setupMonitors() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handlePointerMove(at: NSEvent.mouseLocation)
            }
        }

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleGlobalClick(at: NSEvent.mouseLocation)
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53, self?.appState.islandState.isExpanded == true {
                self?.appState.collapseIsland()
                return nil
            }
            return event
        }

        mousePollTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.appState.settings.isIslandVisible else { return }
                self.handlePointerMove(at: NSEvent.mouseLocation)
            }
        }
    }

    public func reconfigureLayout() {
        let screen = IslandMetrics.targetScreen(preferredName: appState.settings.preferredScreenName)
        let metrics = IslandMetrics.resolve(for: screen, style: appState.settings.displayStyle)
        self.currentScreen = screen
        self.currentMetrics = metrics

        guard let panel else { return }
        let frame = panelFrame(for: screen, metrics: metrics)
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.setFrame(frame, display: true)
        hostingView?.appearance = NSAppearance(named: .darkAqua)
        hostingView?.rootView = DynamicIslandRootView(appState: appState, metrics: metrics)

        if appState.settings.isIslandVisible {
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }

        updatePointerHitTesting(at: NSEvent.mouseLocation)
    }

    private func panelFrame(for screen: NSScreen, metrics: IslandMetrics) -> NSRect {
        let width = metrics.canvasWidth
        let height = metrics.canvasHeight
        let x = screen.frame.midX - (width / 2.0)
        let y = screen.frame.maxY - height
        return NSRect(x: x, y: y, width: width, height: height)
    }

    private func interactiveScreenRect(padding: CGFloat = 0) -> NSRect {
        let size = currentMetrics.contentSize(
            for: appState.islandState,
            compactMode: appState.settings.compactMode,
            listStyle: appState.settings.listTransitionStyle,
            compactWidthOffset: appState.settings.compactWidthOffset
        )
        let x = currentScreen.frame.midX - (size.width / 2.0) - padding
        let y = currentScreen.frame.maxY - currentMetrics.topOffset - size.height - padding
        return NSRect(
            x: x,
            y: y,
            width: size.width + padding * 2,
            height: size.height + padding * 2
        )
    }

    private func updatePointerHitTesting(at location: NSPoint) {
        guard let panel else { return }
        guard appState.settings.isIslandVisible else {
            panel.ignoresMouseEvents = true
            return
        }
        let margin: CGFloat = appState.islandState.isExpanded ? 6 : 2
        let inside = interactiveScreenRect(padding: margin).contains(location)
        if panel.ignoresMouseEvents == inside {
            panel.ignoresMouseEvents = !inside
        }
    }

    private func handlePointerMove(at location: NSPoint) {
        guard appState.settings.isIslandVisible else { return }

        let margin: CGFloat = appState.islandState.isExpanded ? 10 : 3
        let inside = interactiveScreenRect(padding: margin).contains(location)
        updatePointerHitTesting(at: location)

        if inside {
            hoverCloseWorkItem?.cancel()
            hoverCloseWorkItem = nil

            if !isPointerInsideIsland {
                isPointerInsideIsland = true
                if appState.islandState == .compact && appState.settings.hoverToExpand {
                    let delay = Double(max(50, appState.settings.hoverDelayMs)) / 1000.0
                    let item = DispatchWorkItem { [weak self] in
                        guard let self, self.isPointerInsideIsland, self.appState.islandState == .compact else { return }
                        self.appState.expandIsland()
                    }
                    hoverOpenWorkItem?.cancel()
                    hoverOpenWorkItem = item
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
                }
            }
        } else {
            hoverOpenWorkItem?.cancel()
            hoverOpenWorkItem = nil

            if isPointerInsideIsland || appState.islandState.isExpanded {
                isPointerInsideIsland = false
                if appState.islandState.isExpanded && hoverCloseWorkItem == nil {
                    let item = DispatchWorkItem { [weak self] in
                        guard let self, !self.isPointerInsideIsland, self.appState.islandState.isExpanded else { return }
                        self.appState.collapseIsland()
                        self.hoverCloseWorkItem = nil
                    }
                    hoverCloseWorkItem = item
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.30, execute: item)
                }
            }
        }
    }

    private func handleGlobalClick(at location: NSPoint) {
        guard appState.islandState.isExpanded else { return }
        if !interactiveScreenRect(padding: 4).contains(location) {
            appState.collapseIsland()
        }
    }
}

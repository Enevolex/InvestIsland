import AppKit
import BorsaIslandCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var appState: AppState!
    private var islandController: DynamicIslandController!
    private var menuBarController: MenuBarController!
    private var managementWindow: NSWindow?
    private var onboardingWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        appState = AppState()
        islandController = DynamicIslandController(appState: appState)
        menuBarController = MenuBarController(appState: appState)

        appState.onOpenManagementWindow = { [weak self] section in
            self?.showManagementWindow(section: section)
        }

        appState.onOpenOnboardingWindow = { [weak self] in
            self?.showOnboardingWindow()
        }

        // First launch: ask user what to display in Dynamic Island
        if !appState.settings.hasCompletedOnboarding {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
                self?.showOnboardingWindow()
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        islandController?.tearDown()
    }

    private func showOnboardingWindow() {
        if let existing = onboardingWindow {
            NSApp.setActivationPolicy(.regular)
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 670, height: 660),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = appState.t("InvestIsland — Kurulum & Mod Seçimi", "InvestIsland — Setup & Display Mode")
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(
            rootView: SetupWizardView(appState: appState) { [weak self] in
                self?.onboardingWindow?.close()
            }
        )

        onboardingWindow = window
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showManagementWindow(section: ManagementSection) {
        appState.managementSection = section

        if let existing = managementWindow {
            NSApp.setActivationPolicy(.regular)
            existing.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 860, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = appState.t("InvestIsland — Portföy & Ayarlar", "InvestIsland — Portfolio & Settings")
        window.center()
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: ManagementWindowView(appState: appState))

        managementWindow = window
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        let mgmtVisible = managementWindow?.isVisible == true && (notification.object as? NSWindow) != managementWindow
        let wizardVisible = onboardingWindow?.isVisible == true && (notification.object as? NSWindow) != onboardingWindow
        if !mgmtVisible && !wizardVisible {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}

@main
struct BorsaIslandMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = MainActor.assumeIsolated { AppDelegate() }
        app.delegate = delegate
        app.run()
    }
}

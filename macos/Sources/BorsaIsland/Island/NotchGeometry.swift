import AppKit
import BorsaIslandCore
import Foundation

public struct IslandMetrics: Equatable, Sendable {
    public let usesNotchStyle: Bool
    public let hasPhysicalNotch: Bool
    public let physicalNotchWidth: CGFloat
    public let physicalNotchHeight: CGFloat
    public let topOffset: CGFloat

    // Max panel canvas (stays constant to prevent NSWindow resize jitter)
    public let canvasWidth: CGFloat = 680
    public let canvasHeight: CGFloat = 460

    public func contentSize(
        for state: IslandPresentationState,
        compactMode: CompactDisplayMode,
        listStyle: ListTransitionStyle,
        compactWidthOffset: Double = 0
    ) -> CGSize {
        let userDelta = CGFloat(min(max(compactWidthOffset, -40), 220))
        switch state {
        case .compact:
            if usesNotchStyle {
                let notchW = max(180, physicalNotchWidth)
                let height = max(34, physicalNotchHeight)
                let baseWidth: CGFloat
                switch compactMode {
                case .minimal:
                    return CGSize(width: notchW + 14, height: height)
                case .portfolioSummary:
                    baseWidth = notchW + 196
                case .pinnedAsset:
                    baseWidth = notchW + 216
                case .watchlist, .popularMarkets:
                    if listStyle == .marquee {
                        baseWidth = notchW + 300
                    } else if listStyle == .topMover {
                        baseWidth = notchW + 230
                    } else {
                        baseWidth = notchW + 216
                    }
                }
                let finalW = min(canvasWidth - 20, max(notchW + 130, baseWidth + userDelta))
                return CGSize(width: finalW, height: height)
            } else {
                let baseWidth: CGFloat
                switch compactMode {
                case .minimal:
                    return CGSize(width: 112, height: 28)
                case .portfolioSummary:
                    baseWidth = 264
                case .pinnedAsset:
                    baseWidth = 280
                case .watchlist, .popularMarkets:
                    if listStyle == .marquee {
                        baseWidth = 370
                    } else if listStyle == .topMover {
                        baseWidth = 298
                    } else {
                        baseWidth = 284
                    }
                }
                let finalW = min(canvasWidth - 20, max(200, baseWidth + userDelta))
                return CGSize(width: finalW, height: 34)
            }
        case .liveAlert:
            let baseW: CGFloat = usesNotchStyle ? max(424, physicalNotchWidth + 236) : 416
            return CGSize(width: baseW, height: usesNotchStyle ? 96 : 82)
        case .liveNews:
            let baseW: CGFloat = usesNotchStyle ? max(452, physicalNotchWidth + 260) : 444
            return CGSize(width: baseW, height: usesNotchStyle ? 110 : 94)
        case .expanded:
            return CGSize(width: 512, height: 422)
        }
    }

    public static func resolve(for screen: NSScreen, style: IslandDisplayStyle) -> IslandMetrics {
        let hasNotch = screenHasHardwareNotch(screen)
        let notchW = hardwareNotchWidth(screen)
        let notchH = hardwareNotchHeight(screen)

        let usesNotch: Bool
        switch style {
        case .auto:
            usesNotch = hasNotch
        case .notch:
            usesNotch = true
        case .floatingPill:
            usesNotch = false
        }

        let topOffset: CGFloat = usesNotch ? 0 : 8

        return IslandMetrics(
            usesNotchStyle: usesNotch,
            hasPhysicalNotch: hasNotch,
            physicalNotchWidth: usesNotch ? (hasNotch ? notchW : 176) : 0,
            physicalNotchHeight: usesNotch ? (hasNotch ? notchH : 34) : 34,
            topOffset: topOffset
        )
    }

    public static func screenHasHardwareNotch(_ screen: NSScreen) -> Bool {
        if #available(macOS 12.0, *) {
            return screen.safeAreaInsets.top > 0
                && screen.auxiliaryTopLeftArea != nil
                && screen.auxiliaryTopRightArea != nil
        }
        return false
    }

    public static func hardwareNotchWidth(_ screen: NSScreen) -> CGFloat {
        if #available(macOS 12.0, *),
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let gap = screen.frame.width - left.width - right.width
            if gap > 80 && gap < 420 {
                return gap
            }
        }
        return 188
    }

    public static func hardwareNotchHeight(_ screen: NSScreen) -> CGFloat {
        if #available(macOS 12.0, *), screen.safeAreaInsets.top > 0 {
            return screen.safeAreaInsets.top
        }
        return 34
    }

    public static func targetScreen(preferredName: String?) -> NSScreen {
        if let name = preferredName,
           let match = NSScreen.screens.first(where: { $0.localizedName == name }) {
            return match
        }
        if let notched = NSScreen.screens.first(where: { screenHasHardwareNotch($0) }) {
            return notched
        }
        return NSScreen.main ?? NSScreen.screens.first!
    }
}

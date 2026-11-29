import AppKit
import BorsaIslandCore
import SwiftUI

public struct DynamicIslandRootView: View {
    @ObservedObject var appState: AppState
    let metrics: IslandMetrics

    // Strict non-vibrant sRGB opaque colors so fullscreen apps underneath NEVER alter the island's appearance
    private static let solidBlack = Color(nsColor: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 1.0))
    private static let solidObsidian = Color(nsColor: NSColor(srgbRed: 0.04, green: 0.042, blue: 0.055, alpha: 1.0))

    public var body: some View {
        let size = metrics.contentSize(
            for: appState.islandState,
            compactMode: appState.settings.compactMode,
            listStyle: appState.settings.listTransitionStyle,
            compactWidthOffset: appState.settings.compactWidthOffset
        )

        ZStack(alignment: .top) {
            Color.clear

            islandBody(size: size)
                .frame(width: size.width, height: size.height)
                .background(backgroundShell)
                .clipShape(clipMask)
                .overlay(borderOverlay)
                .shadow(
                    color: shadowColor,
                    radius: appState.islandState.isExpanded ? 22 : (metrics.usesNotchStyle ? 6 : 14),
                    x: 0,
                    y: appState.islandState.isExpanded ? 10 : 4
                )
                .padding(.top, metrics.topOffset)
                .animation(.spring(response: 0.36, dampingFraction: 0.80), value: appState.islandState)
                .animation(.spring(response: 0.34, dampingFraction: 0.82), value: appState.settings.compactMode)
                .animation(.spring(response: 0.34, dampingFraction: 0.82), value: appState.settings.listTransitionStyle)
                .animation(.spring(response: 0.28, dampingFraction: 0.84), value: appState.settings.compactWidthOffset)
        }
        .frame(width: metrics.canvasWidth, height: metrics.canvasHeight, alignment: .top)
        .environment(\.colorScheme, .dark)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func islandBody(size: CGSize) -> some View {
        switch appState.islandState {
        case .compact:
            CompactIslandView(appState: appState, metrics: metrics)
                .transition(.opacity)

        case .liveAlert(let alert):
            LiveAlertIslandView(
                alert: alert,
                metrics: metrics,
                lang: appState.lang,
                onInspect: {
                    appState.expandIsland(tab: .watchlist)
                    appState.openDetail(for: alert.symbol)
                },
                onDismiss: {
                    appState.dismissLiveBanner()
                }
            )
            .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))

        case .liveNews(let news):
            LiveNewsIslandView(
                news: news,
                metrics: metrics,
                lang: appState.lang,
                onOpenArticle: {
                    appState.openNewsLink(news)
                    appState.dismissLiveBanner()
                },
                onInspectFeed: {
                    appState.expandIsland(tab: .news)
                },
                onDismiss: {
                    appState.dismissLiveBanner()
                }
            )
            .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))

        case .expanded:
            ExpandedIslandView(appState: appState, metrics: metrics)
                .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
        }
    }

    @ViewBuilder
    private var backgroundShell: some View {
        if metrics.usesNotchStyle {
            Self.solidBlack
        } else {
            Self.solidObsidian
        }
    }

    private var clipMask: AnyShape {
        if metrics.usesNotchStyle {
            let bottomRadius: CGFloat = appState.islandState.isExpanded ? 24 : (appState.islandState.isBanner ? 20 : 14)
            let topRadius: CGFloat = appState.islandState.isExpanded ? 12 : 8
            return AnyShape(NotchIslandShape(topCornerRadius: topRadius, bottomCornerRadius: bottomRadius))
        } else {
            let radius: CGFloat = appState.islandState.isExpanded ? 24 : 18
            return AnyShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
    }

    @ViewBuilder
    private var borderOverlay: some View {
        if metrics.usesNotchStyle {
            // Open side+bottom rim (NEVER strokes the top edge) so the island keeps its crisp silhouette
            // even against dark/black fullscreen apps without showing any top contour.
            if appState.islandState.isExpanded {
                NotchIslandOpenBorderShape(topCornerRadius: 12, bottomCornerRadius: 24)
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.9)
            } else if appState.islandState == .compact {
                NotchIslandOpenBorderShape(topCornerRadius: 8, bottomCornerRadius: 14)
                    .stroke(Color.white.opacity(0.12), lineWidth: 0.8)
            }
        } else {
            let strokeColor: Color = {
                switch appState.islandState {
                case .liveAlert(let alert):
                    return (alert.isPositive ? IslandPalette.positive : IslandPalette.negative).opacity(0.45)
                case .liveNews:
                    return Color.white.opacity(0.18)
                case .expanded:
                    return Color.white.opacity(0.16)
                case .compact:
                    return Color.white.opacity(0.18)
                }
            }()
            let radius: CGFloat = appState.islandState.isExpanded ? 24 : 18
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .stroke(strokeColor, lineWidth: 1.0)
        }
    }

    private var shadowColor: Color {
        switch appState.islandState {
        case .liveAlert(let alert):
            return (alert.isPositive ? IslandPalette.positive : IslandPalette.negative).opacity(0.22)
        case .liveNews:
            return Color.black.opacity(0.45)
        case .expanded:
            return Color.black.opacity(0.55)
        case .compact:
            return Color.black.opacity(0.35)
        }
    }
}

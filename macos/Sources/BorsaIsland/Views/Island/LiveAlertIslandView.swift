import BorsaIslandCore
import SwiftUI

public struct LiveAlertIslandView: View {
    let alert: TriggeredAlert
    let metrics: IslandMetrics
    let lang: ResolvedLanguage
    let onInspect: () -> Void
    let onDismiss: () -> Void

    @State private var pulse = false

    private var accentColor: Color {
        alert.isPositive ? IslandPalette.positive : IslandPalette.negative
    }

    public var body: some View {
        VStack(spacing: 0) {
            if metrics.usesNotchStyle {
                Spacer().frame(height: max(18, metrics.physicalNotchHeight - 14))
            }

            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(pulse ? 0.30 : 0.14))
                        .frame(width: 34, height: 34)
                    Image(systemName: alert.isPositive ? "bell.badge.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(alert.title)
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)

                        Text(MarketFormatting.formatPercent(alert.changePercent))
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(accentColor.opacity(0.18), in: Capsule())
                    }

                    Text(alert.message)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.72))
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(MarketFormatting.formatPrice(alert.price, currency: alert.currency))
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white)

                    Button(action: onDismiss) {
                        Text(lang.text("Kapat", "Dismiss"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.white.opacity(0.55))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, metrics.usesNotchStyle ? 24 : 18)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onInspect)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

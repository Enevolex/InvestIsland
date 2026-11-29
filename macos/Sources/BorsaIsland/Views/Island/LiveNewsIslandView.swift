import BorsaIslandCore
import SwiftUI

public struct LiveNewsIslandView: View {
    let news: MarketNewsItem
    let metrics: IslandMetrics
    let lang: ResolvedLanguage
    let onOpenArticle: () -> Void
    let onInspectFeed: () -> Void
    let onDismiss: () -> Void

    @State private var pulse = false

    public var body: some View {
        VStack(spacing: 0) {
            if metrics.usesNotchStyle {
                Spacer().frame(height: max(18, metrics.physicalNotchHeight - 14))
            }

            HStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(IslandPalette.accent.opacity(pulse ? 0.30 : 0.14))
                        .frame(width: 34, height: 34)
                    Image(systemName: "newspaper.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(IslandPalette.accent)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(lang.text("ÖNEMLİ HABER", "BREAKING NEWS"))
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .tracking(0.6)
                            .foregroundColor(.black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(IslandPalette.gold, in: Capsule())

                        if let sym = news.relatedSymbol, !sym.isEmpty {
                            Text(sym)
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundColor(IslandPalette.accent)
                        }

                        Text(news.publisher)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundColor(IslandPalette.subtleText)
                            .lineLimit(1)
                    }

                    Text(news.title)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 6) {
                    Button(action: onOpenArticle) {
                        Image(systemName: "arrow.up.right.square.fill")
                            .font(.system(size: 14))
                            .foregroundColor(IslandPalette.accent)
                    }
                    .buttonStyle(.plain)
                    .help(lang.text("Haberi Tarayıcıda Aç", "Open Article in Browser"))

                    Button(action: onDismiss) {
                        Text(lang.text("Kapat", "Dismiss"))
                            .font(.system(size: 9.5, weight: .semibold))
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
        .onTapGesture(perform: onInspectFeed)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.95).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}

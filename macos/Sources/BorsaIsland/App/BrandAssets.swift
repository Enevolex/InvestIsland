import AppKit
import SwiftUI

public enum BrandAssets {
    public static let appName = "InvestIsland"

    @MainActor
    public static func loadLogoImage() -> NSImage? {
        if let url = Bundle.main.url(forResource: "InvestIslandLogo", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        if let icon = NSApp.applicationIconImage {
            return icon
        }
        return nil
    }
}

public struct BrandLogoView: View {
    public let size: CGFloat

    public init(size: CGFloat = 44) {
        self.size = size
    }

    public var body: some View {
        if let nsImage = BrandAssets.loadLogoImage() {
            Image(nsImage: nsImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
        } else {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: size * 0.55, weight: .bold))
                .foregroundStyle(IslandPalette.accent)
                .frame(width: size, height: size)
        }
    }
}

import SwiftUI

/// Authentic MacBook Dynamic Island shape:
/// Flushes cleanly to the top screen edge with subtle outward concave "ears",
/// and curves smoothly at the bottom corners.
public struct NotchIslandShape: Shape {
    public var topCornerRadius: CGFloat
    public var bottomCornerRadius: CGFloat

    public init(topCornerRadius: CGFloat = 8, bottomCornerRadius: CGFloat = 18) {
        self.topCornerRadius = topCornerRadius
        self.bottomCornerRadius = bottomCornerRadius
    }

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    public func path(in rect: CGRect) -> Path {
        let tr = min(topCornerRadius, rect.height * 0.45, rect.width * 0.15)
        let br = min(bottomCornerRadius, rect.height * 0.5, rect.width * 0.35)

        var path = Path()
        // Start at top-left outer ear
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        // Concave curve inward-down on top-left
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + tr, y: rect.minY + tr),
            control: CGPoint(x: rect.minX + tr, y: rect.minY)
        )
        // Left vertical edge down to bottom-left corner
        path.addLine(to: CGPoint(x: rect.minX + tr, y: rect.maxY - br))
        // Bottom-left rounded corner
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + tr + br, y: rect.maxY),
            control: CGPoint(x: rect.minX + tr, y: rect.maxY)
        )
        // Bottom horizontal edge
        path.addLine(to: CGPoint(x: rect.maxX - tr - br, y: rect.maxY))
        // Bottom-right rounded corner
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - tr, y: rect.maxY - br),
            control: CGPoint(x: rect.maxX - tr, y: rect.maxY)
        )
        // Right vertical edge up to top-right ear
        path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY + tr))
        // Concave curve outward-up on top-right
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.maxX - tr, y: rect.minY)
        )
        path.closeSubpath()
        return path
    }
}

/// Open border path for Notch mode: strokes ONLY left, bottom, and right curves
/// and NEVER draws a top stroke across the physical notch / screen edge.
public struct NotchIslandOpenBorderShape: Shape {
    public var topCornerRadius: CGFloat
    public var bottomCornerRadius: CGFloat

    public init(topCornerRadius: CGFloat = 8, bottomCornerRadius: CGFloat = 18) {
        self.topCornerRadius = topCornerRadius
        self.bottomCornerRadius = bottomCornerRadius
    }

    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topCornerRadius, bottomCornerRadius) }
        set {
            topCornerRadius = newValue.first
            bottomCornerRadius = newValue.second
        }
    }

    public func path(in rect: CGRect) -> Path {
        let tr = min(topCornerRadius, rect.height * 0.45, rect.width * 0.15)
        let br = min(bottomCornerRadius, rect.height * 0.5, rect.width * 0.35)

        var path = Path()
        path.move(to: CGPoint(x: rect.minX + tr, y: rect.minY + tr))
        path.addLine(to: CGPoint(x: rect.minX + tr, y: rect.maxY - br))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + tr + br, y: rect.maxY),
            control: CGPoint(x: rect.minX + tr, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - tr - br, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - tr, y: rect.maxY - br),
            control: CGPoint(x: rect.maxX - tr, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY + tr))
        return path
    }
}

public enum IslandPalette {
    public static let positive = Color(red: 0.18, green: 0.84, blue: 0.48)
    public static let negative = Color(red: 0.96, green: 0.33, blue: 0.36)
    public static let accent = Color(red: 0.32, green: 0.62, blue: 1.0)
    public static let gold = Color(red: 0.96, green: 0.76, blue: 0.24)
    public static let crypto = Color(red: 0.68, green: 0.48, blue: 0.98)
    public static let cardSurface = Color.white.opacity(0.06)
    public static let cardBorder = Color.white.opacity(0.10)
    public static let subtleText = Color.white.opacity(0.58)

    public static func categoryColor(_ category: String) -> Color {
        switch category {
        case "bist": return Color(red: 0.94, green: 0.36, blue: 0.38)
        case "us": return accent
        case "crypto": return crypto
        default: return gold
        }
    }
}

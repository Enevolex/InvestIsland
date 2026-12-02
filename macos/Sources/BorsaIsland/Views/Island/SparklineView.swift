import SwiftUI

public struct SparklineView: View {
    public let points: [Double]
    public let isPositive: Bool
    public let lineWidth: CGFloat
    public let showAreaGradient: Bool
    public let showEndDot: Bool

    public init(
        points: [Double],
        isPositive: Bool,
        lineWidth: CGFloat = 1.6,
        showAreaGradient: Bool = true,
        showEndDot: Bool = false
    ) {
        self.points = points
        self.isPositive = isPositive
        self.lineWidth = lineWidth
        self.showAreaGradient = showAreaGradient
        self.showEndDot = showEndDot
    }

    private var strokeColor: Color {
        isPositive ? IslandPalette.positive : IslandPalette.negative
    }

    public var body: some View {
        GeometryReader { geo in
            let cleanPoints = points.filter { $0.isFinite }
            if cleanPoints.count >= 2 {
                let minVal = cleanPoints.min() ?? 0
                let maxVal = cleanPoints.max() ?? 1
                let range = max(maxVal - minVal, 0.00001)
                let padY: CGFloat = max(2, lineWidth + 1)
                let usableH = max(1, geo.size.height - padY * 2)
                let stepX = geo.size.width / CGFloat(cleanPoints.count - 1)

                let coords: [CGPoint] = cleanPoints.enumerated().map { idx, value in
                    let x = CGFloat(idx) * stepX
                    let normY = CGFloat((value - minVal) / range)
                    let y = padY + (1 - normY) * usableH
                    return CGPoint(x: x, y: y)
                }

                ZStack {
                    if showAreaGradient {
                        Path { path in
                            guard let first = coords.first, let last = coords.last else { return }
                            path.move(to: CGPoint(x: first.x, y: geo.size.height))
                            path.addLine(to: first)
                            for pt in coords.dropFirst() {
                                path.addLine(to: pt)
                            }
                            path.addLine(to: CGPoint(x: last.x, y: geo.size.height))
                            path.closeSubpath()
                        }
                        .fill(
                            LinearGradient(
                                colors: [strokeColor.opacity(0.28), strokeColor.opacity(0.0)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }

                    Path { path in
                        guard let first = coords.first else { return }
                        path.move(to: first)
                        for pt in coords.dropFirst() {
                            path.addLine(to: pt)
                        }
                    }
                    .stroke(
                        strokeColor,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                    )

                    if showEndDot, let last = coords.last {
                        Circle()
                            .fill(strokeColor)
                            .frame(width: 5, height: 5)
                            .shadow(color: strokeColor.opacity(0.8), radius: 3)
                            .position(last)
                    }
                }
            } else {
                // Flat neutral placeholder line while loading
                Path { path in
                    let midY = geo.size.height / 2
                    path.move(to: CGPoint(x: 0, y: midY))
                    path.addLine(to: CGPoint(x: geo.size.width, y: midY))
                }
                .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
    }
}

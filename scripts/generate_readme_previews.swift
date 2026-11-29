import AppKit
import CoreGraphics
import Foundation

let rootDir = FileManager.default.currentDirectoryPath
let docsDir = "\(rootDir)/docs"
try? FileManager.default.createDirectory(atPath: docsDir, withIntermediateDirectories: true)

func makeCanvas(width: Int, height: Int, draw: (CGContext, CGFloat, CGFloat) -> Void, output: String) throws {
    let scale: CGFloat = 2.0
    let w = CGFloat(width) / scale
    let h = CGFloat(height) / scale

    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: width,
        pixelsHigh: height,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    bitmap.size = NSSize(width: w, height: h)

    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.current = ctx
    draw(ctx.cgContext, w, h)
    NSGraphicsContext.restoreGraphicsState()

    let data = bitmap.representation(using: .png, properties: [:])!
    try data.write(to: URL(fileURLWithPath: output))
    print("✅ Generated \(output)")
}

func drawRounded(_ rect: CGRect, radius: CGFloat, fill: NSColor? = nil, stroke: NSColor? = nil, lineWidth: CGFloat = 1.0) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    if let fill { fill.setFill(); path.fill() }
    if let stroke { stroke.setStroke(); path.lineWidth = lineWidth; path.stroke() }
}

func drawText(_ text: String, rect: CGRect, font: NSFont, color: NSColor, align: NSTextAlignment = .left, wrap: Bool = false) {
    let style = NSMutableParagraphStyle()
    style.alignment = align
    style.lineBreakMode = wrap ? .byWordWrapping : .byTruncatingTail
    if wrap { style.lineSpacing = 2.5 }
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color,
        .paragraphStyle: style
    ]
    (text as NSString).draw(in: rect, withAttributes: attrs)
}

func drawSparkline(points: [CGFloat], in rect: CGRect, color: NSColor) {
    guard points.count >= 2 else { return }
    let minV = points.min() ?? 0
    let maxV = points.max() ?? 1
    let range = max(maxV - minV, 0.001)
    let stepX = rect.width / CGFloat(points.count - 1)

    let path = NSBezierPath()
    for (i, v) in points.enumerated() {
        let x = rect.minX + CGFloat(i) * stepX
        let y = rect.minY + ((v - minV) / range) * rect.height
        if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
        else { path.line(to: CGPoint(x: x, y: y)) }
    }
    color.setStroke()
    path.lineWidth = 1.8
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    path.stroke()
}

// MARK: - 1. Expanded Dynamic Island + Live News Banner UI Showcase (1840x920 -> 920x460)

try makeCanvas(width: 1840, height: 920, draw: { cg, w, h in
    let cs = CGColorSpaceCreateDeviceRGB()
    let bg = CGGradient(
        colorsSpace: cs,
        colors: [
            NSColor(calibratedRed: 0.992, green: 0.992, blue: 0.996, alpha: 1).cgColor,
            NSColor(calibratedRed: 0.945, green: 0.948, blue: 0.962, alpha: 1).cgColor
        ] as CFArray,
        locations: [0, 1]
    )!
    cg.drawLinearGradient(bg, start: CGPoint(x: 0, y: h), end: CGPoint(x: 0, y: 0), options: [])
    drawRounded(CGRect(x: 0.5, y: 0.5, width: w - 1, height: h - 1), radius: 22, stroke: NSColor(calibratedRed: 0.89, green: 0.89, blue: 0.91, alpha: 1))

    // Left panel: Expanded Dynamic Island (Portfolio & Sparklines)
    let leftCard = CGRect(x: 28, y: 34, width: 458, height: 392)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.24).cgColor)
    drawRounded(leftCard, radius: 26, fill: NSColor(calibratedRed: 0.02, green: 0.02, blue: 0.025, alpha: 1))
    cg.restoreGState()
    drawRounded(leftCard, radius: 26, stroke: NSColor.white.withAlphaComponent(0.14), lineWidth: 1)

    // Header pill tabs inside expanded island
    let tabBarRect = CGRect(x: leftCard.minX + 22, y: leftCard.maxY - 46, width: 258, height: 26)
    drawRounded(tabBarRect, radius: 13, fill: NSColor.white.withAlphaComponent(0.08))
    drawRounded(CGRect(x: tabBarRect.minX + 3, y: tabBarRect.minY + 3, width: 66, height: 20), radius: 10, fill: .white)
    drawText("Portföy", rect: CGRect(x: tabBarRect.minX + 3, y: tabBarRect.minY + 4, width: 66, height: 16), font: .systemFont(ofSize: 10.5, weight: .bold), color: .black, align: .center)
    drawText("Takip", rect: CGRect(x: tabBarRect.minX + 74, y: tabBarRect.minY + 4, width: 54, height: 16), font: .systemFont(ofSize: 10.5, weight: .semibold), color: NSColor.white.withAlphaComponent(0.72), align: .center)
    drawText("Haberler", rect: CGRect(x: tabBarRect.minX + 130, y: tabBarRect.minY + 4, width: 64, height: 16), font: .systemFont(ofSize: 10.5, weight: .semibold), color: NSColor.white.withAlphaComponent(0.72), align: .center)
    drawText("Alarmlar", rect: CGRect(x: tabBarRect.minX + 194, y: tabBarRect.minY + 4, width: 62, height: 16), font: .systemFont(ofSize: 10.5, weight: .semibold), color: NSColor.white.withAlphaComponent(0.72), align: .center)

    // Quick mode ribbon
    let ribbonY = leftCard.maxY - 76
    let modeChips = [("Portföy", true), ("Takip", false), ("Popüler", false), ("Sabit", false)]
    var chipX = leftCard.minX + 22
    for (label, active) in modeChips {
        let cw: CGFloat = 54
        drawRounded(CGRect(x: chipX, y: ribbonY, width: cw, height: 19), radius: 9.5, fill: active ? NSColor(calibratedRed: 0.28, green: 0.58, blue: 1.0, alpha: 0.9) : NSColor.white.withAlphaComponent(0.07))
        drawText(label, rect: CGRect(x: chipX, y: ribbonY + 2.5, width: cw, height: 14), font: .systemFont(ofSize: 9.5, weight: .bold), color: active ? .white : NSColor.white.withAlphaComponent(0.6), align: .center)
        chipX += cw + 6
    }

    // Hero Portfolio Summary Card
    let heroRect = CGRect(x: leftCard.minX + 22, y: leftCard.maxY - 196, width: leftCard.width - 44, height: 108)
    drawRounded(heroRect, radius: 14, fill: NSColor.white.withAlphaComponent(0.06), stroke: NSColor.white.withAlphaComponent(0.10), lineWidth: 0.8)

    drawText("TOPLAM PORTFÖY", rect: CGRect(x: heroRect.minX + 14, y: heroRect.maxY - 24, width: 160, height: 14), font: .systemFont(ofSize: 9.5, weight: .bold), color: NSColor.white.withAlphaComponent(0.55))
    drawText("₺428.540,20", rect: CGRect(x: heroRect.minX + 14, y: heroRect.maxY - 54, width: 220, height: 30), font: .monospacedDigitSystemFont(ofSize: 23, weight: .bold), color: .white)
    drawRounded(CGRect(x: heroRect.maxX - 66, y: heroRect.maxY - 38, width: 52, height: 22), radius: 11, fill: NSColor.white.withAlphaComponent(0.12))
    drawText("₺ TRY", rect: CGRect(x: heroRect.maxX - 66, y: heroRect.maxY - 34, width: 52, height: 15), font: .systemFont(ofSize: 10, weight: .bold), color: .white, align: .center)

    // PnL badges
    let green = NSColor(calibratedRed: 0.18, green: 0.84, blue: 0.48, alpha: 1)
    let red = NSColor(calibratedRed: 0.96, green: 0.33, blue: 0.36, alpha: 1)
    let blue = NSColor(calibratedRed: 0.32, green: 0.62, blue: 1.0, alpha: 1)
    let gold = NSColor(calibratedRed: 0.96, green: 0.76, blue: 0.24, alpha: 1)

    drawRounded(CGRect(x: heroRect.minX + 14, y: heroRect.minY + 30, width: 186, height: 22), radius: 7, fill: green.withAlphaComponent(0.13))
    drawText("Günlük   +₺7.740  +1,84%", rect: CGRect(x: heroRect.minX + 20, y: heroRect.minY + 33, width: 174, height: 16), font: .monospacedDigitSystemFont(ofSize: 10, weight: .bold), color: green)

    drawRounded(CGRect(x: heroRect.minX + 208, y: heroRect.minY + 30, width: 192, height: 22), radius: 7, fill: green.withAlphaComponent(0.13))
    drawText("Toplam   +₺64,2B  +17,6%", rect: CGRect(x: heroRect.minX + 214, y: heroRect.minY + 33, width: 180, height: 16), font: .monospacedDigitSystemFont(ofSize: 10, weight: .bold), color: green)

    // Category Allocation Bar
    let barY = heroRect.minY + 13
    drawRounded(CGRect(x: heroRect.minX + 14, y: barY, width: 168, height: 5), radius: 2.5, fill: red)
    drawRounded(CGRect(x: heroRect.minX + 185, y: barY, width: 122, height: 5), radius: 2.5, fill: blue)
    drawRounded(CGRect(x: heroRect.minX + 310, y: barY, width: 90, height: 5), radius: 2.5, fill: gold)

    // Position Rows inside Expanded Island
    let rows: [(String, String, String, String, Bool, NSColor, [CGFloat])] = [
        ("THYAO", "250 adet · ₺314,50", "₺78,6B", "+2,42%", true, red, [302, 305, 304, 309, 312, 311, 314.5]),
        ("NVDA", "18 adet · $146,20", "₺95,9B", "+3,84%", true, blue, [139, 141, 140, 143, 145, 144.8, 146.2]),
        ("GR.ALTIN", "42 gr · ₺3.218,40", "₺135,2B", "+1,05%", true, gold, [3180, 3188, 3194, 3191, 3205, 3212, 3218]),
        ("BTC", "0.034 · $96.450", "₺118,8B", "-0,64%", false, NSColor(calibratedRed: 0.68, green: 0.48, blue: 0.98, alpha: 1), [97400, 97100, 96900, 97050, 96700, 96500, 96450])
    ]

    var rowY = heroRect.minY - 44
    for row in rows {
        let rr = CGRect(x: leftCard.minX + 22, y: rowY, width: leftCard.width - 44, height: 36)
        drawRounded(rr, radius: 9, fill: NSColor.white.withAlphaComponent(0.05))
        drawRounded(CGRect(x: rr.minX + 8, y: rr.minY + 7, width: 3, height: 22), radius: 1.5, fill: row.5)
        drawText(row.0, rect: CGRect(x: rr.minX + 18, y: rr.minY + 17, width: 88, height: 15), font: .systemFont(ofSize: 11.5, weight: .bold), color: .white)
        drawText(row.1, rect: CGRect(x: rr.minX + 18, y: rr.minY + 4, width: 120, height: 13), font: .monospacedDigitSystemFont(ofSize: 9.5, weight: .medium), color: NSColor.white.withAlphaComponent(0.55))

        drawSparkline(points: row.6, in: CGRect(x: rr.minX + 156, y: rr.minY + 10, width: 64, height: 16), color: row.4 ? green : red)

        drawText(row.2, rect: CGRect(x: rr.maxX - 134, y: rr.minY + 10, width: 66, height: 16), font: .monospacedDigitSystemFont(ofSize: 11, weight: .bold), color: .white, align: .right)
        let badgeC = row.4 ? green : red
        drawRounded(CGRect(x: rr.maxX - 60, y: rr.minY + 8, width: 52, height: 20), radius: 10, fill: badgeC.withAlphaComponent(0.16))
        drawText(row.3, rect: CGRect(x: rr.maxX - 60, y: rr.minY + 10.5, width: 52, height: 15), font: .monospacedDigitSystemFont(ofSize: 10, weight: .bold), color: badgeC, align: .center)
        rowY -= 42
    }

    // Footer bar inside expanded island
    drawText("USD/TRY ₺36,45", rect: CGRect(x: leftCard.minX + 24, y: leftCard.minY + 12, width: 110, height: 14), font: .monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold), color: NSColor.white.withAlphaComponent(0.75))
    drawRounded(CGRect(x: leftCard.minX + 132, y: leftCard.minY + 11, width: 120, height: 16), radius: 8, fill: green.withAlphaComponent(0.14))
    drawText("● Twelve Data · Canlı", rect: CGRect(x: leftCard.minX + 132, y: leftCard.minY + 12.5, width: 120, height: 13), font: .systemFont(ofSize: 8.5, weight: .bold), color: green, align: .center)
    drawText("Güncel: 23:54", rect: CGRect(x: leftCard.maxX - 104, y: leftCard.minY + 12, width: 80, height: 14), font: .monospacedDigitSystemFont(ofSize: 9.5, weight: .medium), color: NSColor.white.withAlphaComponent(0.55), align: .right)

    // RIGHT SIDE STACK:
    // Top Right: Live Breaking News Banner Mockup
    let rightX: CGFloat = 512
    let rightW: CGFloat = 380

    drawText("CANLI ÖNEMLİ HABER BİLDİRİMİ", rect: CGRect(x: rightX + 4, y: 404, width: rightW, height: 16), font: .systemFont(ofSize: 10, weight: .bold), color: NSColor(calibratedRed: 0.48, green: 0.48, blue: 0.52, alpha: 1))

    let newsCard = CGRect(x: rightX, y: 306, width: rightW, height: 90)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: NSColor.black.withAlphaComponent(0.18).cgColor)
    drawRounded(newsCard, radius: 22, fill: .black)
    cg.restoreGState()

    drawRounded(CGRect(x: newsCard.minX + 18, y: newsCard.midY - 17, width: 34, height: 34), radius: 17, fill: blue.withAlphaComponent(0.22))
    drawText("N", rect: CGRect(x: newsCard.minX + 18, y: newsCard.midY - 10, width: 34, height: 20), font: .systemFont(ofSize: 14, weight: .bold), color: blue, align: .center)

    drawRounded(CGRect(x: newsCard.minX + 64, y: newsCard.maxY - 28, width: 78, height: 15), radius: 7.5, fill: gold)
    drawText("ÖNEMLİ HABER", rect: CGRect(x: newsCard.minX + 64, y: newsCard.maxY - 26.5, width: 78, height: 12), font: .systemFont(ofSize: 8.5, weight: .black), color: .black, align: .center)
    drawText("BloombergHT · BIST100", rect: CGRect(x: newsCard.minX + 148, y: newsCard.maxY - 27, width: 170, height: 14), font: .systemFont(ofSize: 9.5, weight: .semibold), color: NSColor.white.withAlphaComponent(0.6))

    drawText("TCMB faiz kararı sonrası BIST 100 gün içinde yeni zirve test ediyor", rect: CGRect(x: newsCard.minX + 64, y: newsCard.minY + 12, width: rightW - 86, height: 42), font: .systemFont(ofSize: 12, weight: .semibold), color: .white, wrap: true)

    // Middle Right: Live Price Alert Banner Mockup
    drawText("FİYAT & SERT HAREKET UYARISI", rect: CGRect(x: rightX + 4, y: 266, width: rightW, height: 16), font: .systemFont(ofSize: 10, weight: .bold), color: NSColor(calibratedRed: 0.48, green: 0.48, blue: 0.52, alpha: 1))

    let alertCard = CGRect(x: rightX, y: 180, width: rightW, height: 78)
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: NSColor.black.withAlphaComponent(0.18).cgColor)
    drawRounded(alertCard, radius: 22, fill: .black)
    cg.restoreGState()

    drawRounded(CGRect(x: alertCard.minX + 18, y: alertCard.midY - 16, width: 32, height: 32), radius: 16, fill: green.withAlphaComponent(0.22))
    drawText("▲", rect: CGRect(x: alertCard.minX + 18, y: alertCard.midY - 9, width: 32, height: 18), font: .systemFont(ofSize: 12, weight: .bold), color: green, align: .center)

    drawText("THYAO Fiyat Alarmı", rect: CGRect(x: alertCard.minX + 62, y: alertCard.maxY - 30, width: 160, height: 16), font: .systemFont(ofSize: 12, weight: .bold), color: .white)
    drawText("Hedef fiyat aşıldı (₺310,00)", rect: CGRect(x: alertCard.minX + 62, y: alertCard.minY + 18, width: 190, height: 16), font: .systemFont(ofSize: 10.5, weight: .medium), color: NSColor.white.withAlphaComponent(0.68))

    drawText("₺314,50", rect: CGRect(x: alertCard.maxX - 96, y: alertCard.maxY - 30, width: 78, height: 16), font: .monospacedDigitSystemFont(ofSize: 12.5, weight: .bold), color: .white, align: .right)
    drawText("+2,42%", rect: CGRect(x: alertCard.maxX - 96, y: alertCard.minY + 18, width: 78, height: 16), font: .monospacedDigitSystemFont(ofSize: 10.5, weight: .bold), color: green, align: .right)

    // Bottom Right: Minimalist Data & News Source Card
    let infoCard = CGRect(x: rightX, y: 34, width: rightW, height: 124)
    drawRounded(infoCard, radius: 18, fill: .white, stroke: NSColor(calibratedRed: 0.88, green: 0.88, blue: 0.91, alpha: 1))
    drawText("Esnek Veri & Haber Kaynakları", rect: CGRect(x: infoCard.minX + 18, y: infoCard.maxY - 30, width: rightW - 36, height: 18), font: .systemFont(ofSize: 13, weight: .semibold), color: NSColor(calibratedRed: 0.11, green: 0.11, blue: 0.12, alpha: 1))
    drawText("• Ücretsiz başlangıç (Yahoo Finance · ~15dk gecikmeli)\n• Gecikmesiz API: Twelve Data, Finnhub, Alpha Vantage\n• Haberler: BloombergHT, Investing TR, CNBC, CoinDesk\n• Tam ekran uygulamalarda sabit koyu görünüm", rect: CGRect(x: infoCard.minX + 18, y: infoCard.minY + 10, width: rightW - 36, height: 78), font: .systemFont(ofSize: 11, weight: .regular), color: NSColor(calibratedRed: 0.36, green: 0.36, blue: 0.40, alpha: 1), wrap: true)

}, output: "\(docsDir)/ui-showcase.png")

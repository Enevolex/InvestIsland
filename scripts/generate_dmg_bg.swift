import AppKit
import CoreGraphics
import Foundation

// Apple-minimalist Retina DMG installer background (1200x760 -> 600x380 Finder window)
let width = 1200
let height = 760
let scale: CGFloat = 2.0
let logicalW = CGFloat(width) / scale   // 600
let logicalH = CGFloat(height) / scale  // 380

let rootDir = FileManager.default.currentDirectoryPath
let outputPath = "\(rootDir)/assets/dmg_background.png"

guard let bitmap = NSBitmapImageRep(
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
) else {
    fatalError("Failed to create bitmap")
}
bitmap.size = NSSize(width: logicalW, height: logicalH)

NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGraphicsContext.current = ctx
let cg = ctx.cgContext

// 1. Clean Apple surface gradient (#FFFFFF -> #F5F5F7)
let colorSpace = CGColorSpaceCreateDeviceRGB()
let bgColors = [
    NSColor(calibratedRed: 0.992, green: 0.992, blue: 0.996, alpha: 1.0).cgColor,
    NSColor(calibratedRed: 0.955, green: 0.955, blue: 0.965, alpha: 1.0).cgColor
] as CFArray
let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0])!
cg.drawLinearGradient(
    bgGrad,
    start: CGPoint(x: 0, y: logicalH),
    end: CGPoint(x: 0, y: 0),
    options: []
)

// 2. Clean Apple typography at top center
let centerStyle = NSMutableParagraphStyle()
centerStyle.alignment = .center

let titleAttr: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 25, weight: .semibold),
    .foregroundColor: NSColor(calibratedRed: 0.11, green: 0.11, blue: 0.12, alpha: 1.0),
    .kern: -0.4,
    .paragraphStyle: centerStyle
]
("InvestIsland" as NSString).draw(
    in: CGRect(x: 40, y: logicalH - 70, width: logicalW - 80, height: 32),
    withAttributes: titleAttr
)

let subAttr: [NSAttributedString.Key: Any] = [
    .font: NSFont.systemFont(ofSize: 12.5, weight: .regular),
    .foregroundColor: NSColor(calibratedRed: 0.48, green: 0.48, blue: 0.51, alpha: 1.0),
    .paragraphStyle: centerStyle
]
("Yüklemek için Applications klasörüne sürükleyin" as NSString).draw(
    in: CGRect(x: 40, y: logicalH - 96, width: logicalW - 80, height: 22),
    withAttributes: subAttr
)

// 3. Minimalist slender arrow centered between icons:
// Finder icons at (170, 215) and (430, 215) in top-down coords -> Cocoa y = 380 - 215 = 165
let arrowY: CGFloat = 172
let arrowStartX: CGFloat = 266
let arrowEndX: CGFloat = 334

let arrowColor = NSColor(calibratedRed: 0.72, green: 0.72, blue: 0.76, alpha: 1.0)
arrowColor.setStroke()

let shaft = NSBezierPath()
shaft.move(to: CGPoint(x: arrowStartX, y: arrowY))
shaft.line(to: CGPoint(x: arrowEndX - 2, y: arrowY))
shaft.lineWidth = 2.0
shaft.lineCapStyle = .round
shaft.stroke()

let chevron = NSBezierPath()
chevron.move(to: CGPoint(x: arrowEndX - 10, y: arrowY + 7.5))
chevron.line(to: CGPoint(x: arrowEndX, y: arrowY))
chevron.line(to: CGPoint(x: arrowEndX - 10, y: arrowY - 7.5))
chevron.lineWidth = 2.0
chevron.lineCapStyle = .round
chevron.lineJoinStyle = .round
chevron.stroke()

NSGraphicsContext.restoreGraphicsState()

if let pngData = bitmap.representation(using: .png, properties: [:]) {
    try pngData.write(to: URL(fileURLWithPath: outputPath))
    print("✅ Generated Apple-minimalist DMG background: \(outputPath)")
} else {
    fatalError("Failed to encode PNG")
}

import AppKit
import CoreGraphics
import Foundation

@discardableResult
func drawIcon(size: CGFloat, to url: URL) -> Bool {
    let width = Int(size), height = Int(size)
    guard let ctx = CGContext(
        data: nil, width: width, height: height,
        bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return false }

    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let cornerRadius: CGFloat = size * 0.2237 // matches macOS big sur icon radius
    let path = CGPath(roundedRect: rect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // Background: dark panel
    ctx.addPath(path)
    ctx.setFillColor(CGColor(srgbRed: 0.07, green: 0.07, blue: 0.08, alpha: 1))
    ctx.fillPath()

    // Accent gradient rounded square inside
    let inset = size * 0.18
    let innerRect = rect.insetBy(dx: inset, dy: inset)
    let innerRadius = cornerRadius * 0.55
    let innerPath = CGPath(roundedRect: innerRect, cornerWidth: innerRadius, cornerHeight: innerRadius, transform: nil)
    ctx.saveGState()
    ctx.addPath(innerPath)
    ctx.clip()
    let colors = [
        CGColor(srgbRed: 1.0, green: 0.31, blue: 0.17, alpha: 1),
        CGColor(srgbRed: 1.0, green: 0.53, blue: 0.31, alpha: 1)
    ] as CFArray
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: innerRect.minX, y: innerRect.maxY),
                          end: CGPoint(x: innerRect.maxX, y: innerRect.minY), options: [])
    ctx.restoreGState()

    // Big "01" text in white
    let textStr = "01"
    let fontSize = size * 0.38
    let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white,
        .kern: -fontSize * 0.04
    ]
    let attr = NSAttributedString(string: textStr, attributes: attrs)
    let textSize = attr.size()
    let textOrigin = CGPoint(x: (size - textSize.width) / 2, y: (size - textSize.height) / 2 - size * 0.02)

    let nsCtx = NSGraphicsContext(cgContext: ctx, flipped: false)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    attr.draw(at: textOrigin)
    NSGraphicsContext.restoreGraphicsState()

    // Small "BRDX" badge at top
    let brandStr = "BRDX"
    let brandFont = NSFont.systemFont(ofSize: size * 0.075, weight: .bold)
    let brandAttrs: [NSAttributedString.Key: Any] = [
        .font: brandFont,
        .foregroundColor: NSColor.white.withAlphaComponent(0.85),
        .kern: size * 0.01
    ]
    let brandAttr = NSAttributedString(string: brandStr, attributes: brandAttrs)
    let brandSize = brandAttr.size()
    let brandY = size * 0.78
    let brandOrigin = CGPoint(x: (size - brandSize.width) / 2, y: brandY)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = nsCtx
    brandAttr.draw(at: brandOrigin)
    NSGraphicsContext.restoreGraphicsState()

    guard let image = ctx.makeImage() else { return false }
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else { return false }
    try? data.write(to: url)
    return true
}

let outDir = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let specs: [(name: String, size: CGFloat)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
for spec in specs {
    let url = outDir.appendingPathComponent(spec.name)
    drawIcon(size: spec.size, to: url)
    print("wrote \(spec.name)")
}

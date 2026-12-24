import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    fputs("usage: generate-icon.swift <AppIcon.iconset>\n", stderr)
    exit(2)
}

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let variants: [(name: String, pixels: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

func drawIcon(pixels: Int) -> Data {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        fatalError("Could not allocate icon bitmap")
    }

    let size = CGFloat(pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high

    let backgroundRect = NSRect(
        x: size * 0.06,
        y: size * 0.06,
        width: size * 0.88,
        height: size * 0.88
    )
    let background = NSBezierPath(
        roundedRect: backgroundRect,
        xRadius: size * 0.22,
        yRadius: size * 0.22
    )
    let gradient = NSGradient(
        starting: NSColor(calibratedRed: 0.12, green: 0.16, blue: 0.30, alpha: 1),
        ending: NSColor(calibratedRed: 0.035, green: 0.055, blue: 0.13, alpha: 1)
    )
    gradient?.draw(in: background, angle: -90)

    NSColor.white.withAlphaComponent(0.12).setStroke()
    background.lineWidth = max(1, size * 0.012)
    background.stroke()

    let caretRect = NSRect(
        x: size * 0.405,
        y: size * 0.235,
        width: size * 0.065,
        height: size * 0.53
    )
    let caret = NSBezierPath(
        roundedRect: caretRect,
        xRadius: size * 0.032,
        yRadius: size * 0.032
    )
    NSColor.white.withAlphaComponent(0.94).setFill()
    caret.fill()

    let glowRect = NSRect(
        x: size * 0.49,
        y: size * 0.315,
        width: size * 0.35,
        height: size * 0.35
    )
    NSColor(calibratedRed: 1, green: 0.47, blue: 0, alpha: 0.16).setFill()
    NSBezierPath(ovalIn: glowRect).fill()

    let dotRect = NSRect(
        x: size * 0.545,
        y: size * 0.375,
        width: size * 0.255,
        height: size * 0.255
    )
    let dot = NSBezierPath(ovalIn: dotRect)
    NSColor(calibratedRed: 1, green: 0.47, blue: 0, alpha: 0.96).setFill()
    dot.fill()

    NSColor.white.withAlphaComponent(0.22).setStroke()
    dot.lineWidth = max(0.5, size * 0.008)
    dot.stroke()

    NSGraphicsContext.current?.flushGraphics()
    NSGraphicsContext.restoreGraphicsState()

    guard let data = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Could not encode icon PNG")
    }
    return data
}

try FileManager.default.createDirectory(
    at: outputDirectory,
    withIntermediateDirectories: true
)

for variant in variants {
    try drawIcon(pixels: variant.pixels).write(
        to: outputDirectory.appendingPathComponent(variant.name)
    )
}

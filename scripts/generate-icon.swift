#!/usr/bin/env swift

import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconsetURL = root.appending(path: "Assets/Tunnelist.iconset", directoryHint: .isDirectory)
let outputURL = root.appending(path: "Assets/Tunnelist.icns")

try? FileManager.default.removeItem(at: iconsetURL)
try FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)

struct IconSize {
    let points: Int
    let scale: Int
    let filename: String

    var pixels: Int { points * scale }
}

let sizes = [
    IconSize(points: 16, scale: 1, filename: "icon_16x16.png"),
    IconSize(points: 16, scale: 2, filename: "icon_16x16@2x.png"),
    IconSize(points: 32, scale: 1, filename: "icon_32x32.png"),
    IconSize(points: 32, scale: 2, filename: "icon_32x32@2x.png"),
    IconSize(points: 128, scale: 1, filename: "icon_128x128.png"),
    IconSize(points: 128, scale: 2, filename: "icon_128x128@2x.png"),
    IconSize(points: 256, scale: 1, filename: "icon_256x256.png"),
    IconSize(points: 256, scale: 2, filename: "icon_256x256@2x.png"),
    IconSize(points: 512, scale: 1, filename: "icon_512x512.png"),
    IconSize(points: 512, scale: 2, filename: "icon_512x512@2x.png")
]

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: red / 255, green: green / 255, blue: blue / 255, alpha: alpha)
}

func drawIcon(pixels: Int) -> NSImage {
    let size = NSSize(width: pixels, height: pixels)
    let image = NSImage(size: size)
    image.lockFocus()
    defer { image.unlockFocus() }

    let scale = CGFloat(pixels) / 1024
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
        NSRect(x: x * scale, y: y * scale, width: w * scale, height: h * scale)
    }
    func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
        NSPoint(x: x * scale, y: y * scale)
    }
    func strokePath(_ path: NSBezierPath, _ color: NSColor, _ width: CGFloat, lineCap: NSBezierPath.LineCapStyle = .round) {
        color.setStroke()
        path.lineWidth = width * scale
        path.lineCapStyle = lineCap
        path.stroke()
    }
    func fillPath(_ path: NSBezierPath, _ color: NSColor) {
        color.setFill()
        path.fill()
    }

    NSGraphicsContext.current?.imageInterpolation = .high

    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.26)
    shadow.shadowOffset = NSSize(width: 0, height: -18 * scale)
    shadow.shadowBlurRadius = 34 * scale
    shadow.set()

    let base = NSBezierPath(roundedRect: rect(88, 88, 848, 848), xRadius: 216 * scale, yRadius: 216 * scale)
    let gradient = NSGradient(colors: [
        color(22, 26, 34),
        color(36, 46, 62),
        color(12, 18, 28)
    ])!
    gradient.draw(in: base, angle: 135)
    NSShadow().set()

    let rim = NSBezierPath(roundedRect: rect(108, 108, 808, 808), xRadius: 196 * scale, yRadius: 196 * scale)
    strokePath(rim, color(255, 255, 255, 0.10), 18)

    let serverBack = NSBezierPath(roundedRect: rect(586, 260, 216, 498), xRadius: 48 * scale, yRadius: 48 * scale)
    fillPath(serverBack, color(235, 242, 255, 0.11))
    strokePath(serverBack, color(232, 239, 255, 0.32), 12)

    for y in [330, 440, 550, 660] as [CGFloat] {
        let slot = NSBezierPath(roundedRect: rect(626, y, 136, 44), xRadius: 18 * scale, yRadius: 18 * scale)
        fillPath(slot, color(235, 242, 255, 0.18))
        let led = NSBezierPath(ovalIn: rect(726, y + 13, 18, 18))
        fillPath(led, color(82, 235, 147))
    }

    let local = NSBezierPath(roundedRect: rect(238, 550, 230, 150), xRadius: 34 * scale, yRadius: 34 * scale)
    fillPath(local, color(236, 244, 255, 0.14))
    strokePath(local, color(231, 240, 255, 0.35), 12)
    let stand = NSBezierPath()
    stand.move(to: point(322, 550))
    stand.line(to: point(298, 498))
    stand.line(to: point(410, 498))
    stand.line(to: point(386, 550))
    fillPath(stand, color(236, 244, 255, 0.18))

    let tunnelGlow = NSShadow()
    tunnelGlow.shadowColor = color(79, 154, 255, 0.75)
    tunnelGlow.shadowBlurRadius = 34 * scale
    tunnelGlow.shadowOffset = .zero
    tunnelGlow.set()

    let upper = NSBezierPath()
    upper.move(to: point(430, 636))
    upper.curve(to: point(626, 682), controlPoint1: point(500, 700), controlPoint2: point(548, 712))
    strokePath(upper, color(83, 166, 255), 34)

    let lower = NSBezierPath()
    lower.move(to: point(430, 596))
    lower.curve(to: point(626, 430), controlPoint1: point(512, 542), controlPoint2: point(548, 430))
    strokePath(lower, color(82, 235, 147), 34)
    NSShadow().set()

    for (x, y, c) in [(430, 636, color(83, 166, 255)), (626, 682, color(83, 166, 255)), (430, 596, color(82, 235, 147)), (626, 430, color(82, 235, 147))] {
        let dot = NSBezierPath(ovalIn: rect(CGFloat(x) - 26, CGFloat(y) - 26, 52, 52))
        fillPath(dot, c)
        strokePath(dot, color(255, 255, 255, 0.78), 8)
    }

    let lockBody = NSBezierPath(roundedRect: rect(282, 292, 168, 130), xRadius: 34 * scale, yRadius: 34 * scale)
    fillPath(lockBody, color(244, 248, 255, 0.16))
    strokePath(lockBody, color(244, 248, 255, 0.32), 10)
    let lockArc = NSBezierPath()
    lockArc.appendArc(withCenter: point(366, 420), radius: 64 * scale, startAngle: 0, endAngle: 180)
    strokePath(lockArc, color(244, 248, 255, 0.42), 20)

    let keyhole = NSBezierPath(ovalIn: rect(350, 342, 32, 32))
    fillPath(keyhole, color(82, 235, 147))
    let keyStem = NSBezierPath(roundedRect: rect(358, 364, 16, 34), xRadius: 8 * scale, yRadius: 8 * scale)
    fillPath(keyStem, color(82, 235, 147))

    return image
}

func writePNG(_ image: NSImage, to url: URL) throws {
    guard let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let data = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "TunnelistIcon", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not render PNG"])
    }
    try data.write(to: url)
}

for size in sizes {
    let image = drawIcon(pixels: size.pixels)
    try writePNG(image, to: iconsetURL.appending(path: size.filename))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", iconsetURL.path(percentEncoded: false), "-o", outputURL.path(percentEncoded: false)]
try process.run()
process.waitUntilExit()
if process.terminationStatus != 0 {
    throw NSError(domain: "TunnelistIcon", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "iconutil failed"])
}

print(outputURL.path(percentEncoded: false))

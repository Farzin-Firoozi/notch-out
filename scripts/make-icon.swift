#!/usr/bin/env swift
// Draws the app icon into App/Assets.xcassets. Run from the repo root: swift scripts/make-icon.swift
import AppKit

let folder = URL(fileURLWithPath: "App/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func gradient(_ colors: [CGColor]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: nil)!
}

/// Draws on a 1024 point canvas with the origin at the top left.
func draw(_ c: CGContext) {
    // Standard macOS icon shape: 824 points wide with room for the shadow.
    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = CGPath(roundedRect: tile, cornerWidth: 186, cornerHeight: 186, transform: nil)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: color(0x000000, 0.35))
    c.addPath(shape); c.setFillColor(color(0x3B5BDB)); c.fillPath()
    c.restoreGState()

    c.addPath(shape); c.clip()
    c.drawLinearGradient(gradient([color(0x6EA8FF), color(0x3D4FD8)]), start: CGPoint(x: 512, y: 100), end: CGPoint(x: 512, y: 924), options: [])
    // The app's glow, from the middle of the top edge.
    c.drawRadialGradient(gradient([color(0xFFFFFF, 0.5), color(0xFFFFFF, 0)]), startCenter: CGPoint(x: 512, y: 300), startRadius: 0, endCenter: CGPoint(x: 512, y: 300), endRadius: 480, options: [])

    // Eye: an almond whose top is tucked under the notch.
    let eye = CGMutablePath()
    eye.move(to: CGPoint(x: 176, y: 556))
    eye.addCurve(to: CGPoint(x: 848, y: 556), control1: CGPoint(x: 330, y: 280), control2: CGPoint(x: 694, y: 280))
    eye.addCurve(to: CGPoint(x: 176, y: 556), control1: CGPoint(x: 694, y: 856), control2: CGPoint(x: 330, y: 856))
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -14), blur: 36, color: color(0x10195E, 0.4))
    c.addPath(eye); c.setFillColor(color(0xFFFFFF)); c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(eye); c.clip()
    let iris = CGRect(x: 512 - 152, y: 566 - 152, width: 304, height: 304)
    c.setFillColor(color(0x2B3FC4)); c.fillEllipse(in: iris)
    c.setFillColor(color(0x0B0D1A)); c.fillEllipse(in: iris.insetBy(dx: 66, dy: 66))
    c.setFillColor(color(0xFFFFFF)); c.fillEllipse(in: CGRect(x: 548, y: 480, width: 68, height: 68))
    c.restoreGState()

    // Notch, with the same flared top corners as in the app.
    let (left, right, bottom, flare, radius): (CGFloat, CGFloat, CGFloat, CGFloat, CGFloat) = (262, 762, 372, 36, 92)
    let notch = CGMutablePath()
    notch.move(to: CGPoint(x: left - flare, y: 100))
    notch.addQuadCurve(to: CGPoint(x: left, y: 100 + flare), control: CGPoint(x: left, y: 100))
    notch.addLine(to: CGPoint(x: left, y: bottom - radius))
    notch.addQuadCurve(to: CGPoint(x: left + radius, y: bottom), control: CGPoint(x: left, y: bottom))
    notch.addLine(to: CGPoint(x: right - radius, y: bottom))
    notch.addQuadCurve(to: CGPoint(x: right, y: bottom - radius), control: CGPoint(x: right, y: bottom))
    notch.addLine(to: CGPoint(x: right, y: 100 + flare))
    notch.addQuadCurve(to: CGPoint(x: right + flare, y: 100), control: CGPoint(x: right, y: 100))
    notch.closeSubpath()
    c.addPath(notch); c.setFillColor(color(0x000000)); c.fillPath()
}

func png(_ pixels: Int) -> Data {
    let c = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    c.interpolationQuality = .high
    let scale = CGFloat(pixels) / 1024
    c.translateBy(x: 0, y: CGFloat(pixels)); c.scaleBy(x: scale, y: -scale)
    draw(c)
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
var images: [[String: String]] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)x\(size)@\(scale)x.png"
        try png(size * scale).write(to: folder.appending(path: name))
        images.append(["idiom": "mac", "size": "\(size)x\(size)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys]).write(to: folder.appending(path: "Contents.json"))

#!/usr/bin/env swift
// Generates PlistInspector AppIcon.iconset/*.png by drawing with Core Graphics,
// then run `iconutil -c icns` to produce AppIcon.icns. No external deps.
import Foundation
import AppKit
import CoreGraphics

let scriptDir = URL(fileURLWithPath: CommandLine.arguments[0])
    .deletingLastPathComponent()
let projectRoot = scriptDir.deletingLastPathComponent()
let iconsetDir = projectRoot
    .appendingPathComponent("PlistInspector/Assets.xcassets/AppIcon.appiconset")

let sizes: [(name: String, px: Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]

func render(size: Int) -> Data {
    let s = CGFloat(size)
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                        bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high

    // ----- Background: rounded square with a vertical gradient -----
    let bgRect = CGRect(x: 0, y: 0, width: s, height: s)
    let radius = s * 0.225  // macOS-style squircle approximation
    let bgPath = CGPath(roundedRect: bgRect, cornerWidth: radius, cornerHeight: radius, transform: nil)
    ctx.saveGState()
    ctx.addPath(bgPath); ctx.clip()
    let top = CGColor(red: 0.18, green: 0.34, blue: 0.78, alpha: 1)   // deep blue
    let bot = CGColor(red: 0.30, green: 0.62, blue: 0.95, alpha: 1)   // sky
    let grad = CGGradient(colorsSpace: cs, colors: [top, bot] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: 0, y: s),
                           end: CGPoint(x: 0, y: 0), options: [])
    ctx.restoreGState()

    // Subtle inner highlight
    ctx.saveGState()
    ctx.addPath(bgPath); ctx.clip()
    let hlGrad = CGGradient(colorsSpace: cs,
                            colors: [CGColor(red: 1, green: 1, blue: 1, alpha: 0.18),
                                     CGColor(red: 1, green: 1, blue: 1, alpha: 0)] as CFArray,
                            locations: [0, 1])!
    ctx.drawLinearGradient(hlGrad, start: CGPoint(x: 0, y: s),
                           end: CGPoint(x: 0, y: s * 0.55), options: [])
    ctx.restoreGState()

    // ----- "Document" card -----
    let cardW = s * 0.62
    let cardH = s * 0.74
    let cardX = (s - cardW) / 2 - s * 0.04
    let cardY = (s - cardH) / 2
    let cardRect = CGRect(x: cardX, y: cardY, width: cardW, height: cardH)
    let cardRadius = s * 0.06

    // Drop shadow for depth
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.012),
                  blur: s * 0.04,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.35))
    ctx.setFillColor(CGColor(red: 0.97, green: 0.98, blue: 1.0, alpha: 1))
    ctx.addPath(CGPath(roundedRect: cardRect, cornerWidth: cardRadius,
                       cornerHeight: cardRadius, transform: nil))
    ctx.fillPath()
    ctx.restoreGState()

    // Card border
    ctx.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.08))
    ctx.setLineWidth(max(1, s * 0.004))
    ctx.addPath(CGPath(roundedRect: cardRect, cornerWidth: cardRadius,
                       cornerHeight: cardRadius, transform: nil))
    ctx.strokePath()

    // ----- Plist rows: key (dark) + value pill (accent) -----
    let rows = 5
    let rowH = cardH / CGFloat(rows + 2)
    let padX = cardW * 0.10
    let keyW = cardW * 0.32
    let valW = cardW * 0.42
    let barH = rowH * 0.46
    for i in 0..<rows {
        let y = cardRect.maxY - rowH * CGFloat(i + 1) - rowH * 0.5 - barH / 2
        // Key bar (dark grey)
        let keyRect = CGRect(x: cardRect.minX + padX, y: y, width: keyW, height: barH)
        ctx.setFillColor(CGColor(red: 0.20, green: 0.24, blue: 0.32, alpha: 1))
        ctx.addPath(CGPath(roundedRect: keyRect,
                           cornerWidth: barH / 2, cornerHeight: barH / 2, transform: nil))
        ctx.fillPath()
        // Value bar — alternate two accent colors so it reads as "data"
        let valColor = i % 2 == 0
            ? CGColor(red: 0.30, green: 0.62, blue: 0.95, alpha: 1)
            : CGColor(red: 0.55, green: 0.78, blue: 0.42, alpha: 1)
        ctx.setFillColor(valColor)
        let valRect = CGRect(x: keyRect.maxX + cardW * 0.04, y: y,
                             width: valW, height: barH)
        ctx.addPath(CGPath(roundedRect: valRect,
                           cornerWidth: barH / 2, cornerHeight: barH / 2, transform: nil))
        ctx.fillPath()
    }

    // ----- Magnifying glass (lower right, overlapping the card) -----
    let glassR = s * 0.18
    let glassCX = cardRect.maxX - s * 0.02
    let glassCY = cardRect.minY + s * 0.06
    let glassRect = CGRect(x: glassCX - glassR, y: glassCY - glassR,
                           width: glassR * 2, height: glassR * 2)

    // Handle first (drawn behind the lens)
    let handleStart = CGPoint(x: glassCX + glassR * 0.62, y: glassCY - glassR * 0.62)
    let handleEnd = CGPoint(x: glassCX + glassR * 1.55, y: glassCY - glassR * 1.55)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.008),
                  blur: s * 0.02,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.3))
    ctx.setStrokeColor(CGColor(red: 0.97, green: 0.98, blue: 1.0, alpha: 1))
    ctx.setLineWidth(s * 0.05)
    ctx.setLineCap(.round)
    ctx.move(to: handleStart); ctx.addLine(to: handleEnd); ctx.strokePath()
    ctx.restoreGState()

    // Lens ring
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.008),
                  blur: s * 0.025,
                  color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.35))
    ctx.setStrokeColor(CGColor(red: 0.97, green: 0.98, blue: 1.0, alpha: 1))
    ctx.setLineWidth(s * 0.055)
    ctx.strokeEllipse(in: glassRect)
    ctx.restoreGState()

    // Lens fill (translucent so the card peeks through)
    ctx.saveGState()
    ctx.addEllipse(in: glassRect); ctx.clip()
    let lensGrad = CGGradient(colorsSpace: cs,
        colors: [CGColor(red: 1, green: 1, blue: 1, alpha: 0.55),
                 CGColor(red: 0.30, green: 0.62, blue: 0.95, alpha: 0.30)] as CFArray,
        locations: [0, 1])!
    ctx.drawLinearGradient(lensGrad,
                           start: CGPoint(x: glassRect.minX, y: glassRect.maxY),
                           end: CGPoint(x: glassRect.maxX, y: glassRect.minY),
                           options: [])
    // Specular highlight inside the lens
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.55))
    let hl = CGRect(x: glassRect.minX + glassR * 0.25,
                    y: glassRect.maxY - glassR * 0.7,
                    width: glassR * 0.6, height: glassR * 0.25)
    ctx.fillEllipse(in: hl)
    ctx.restoreGState()

    let cgImage = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: cgImage)
    return rep.representation(using: .png, properties: [:])!
}

try? FileManager.default.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

for entry in sizes {
    let data = render(size: entry.px)
    let url = iconsetDir.appendingPathComponent(entry.name)
    try data.write(to: url)
    print("wrote \(entry.name) (\(entry.px)x\(entry.px), \(data.count) bytes)")
}

print("Done. Icon images written to \(iconsetDir.path)")

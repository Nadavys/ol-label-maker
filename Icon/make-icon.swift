// Draws the Label Maker app icon (1024×1024 PNG) with Core Graphics.
// Usage: swift make-icon.swift OUT.png
import AppKit
import CoreGraphics

let out = CommandLine.arguments.dropFirst().first ?? "icon-1024.png"
let size = 1024
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
func gradient(_ colors: [CGColor], _ locs: [CGFloat]? = nil) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: colors as CFArray, locations: locs)!
}

// MARK: Tile (macOS icon grid: 824 pt body, centered, ~185 pt corners)
let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: rgb(0x000000, 0.30))
ctx.addPath(tilePath); ctx.setFillColor(rgb(0x2A4BD7)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(tilePath); ctx.clip()
ctx.drawLinearGradient(gradient([rgb(0x5B8CFF), rgb(0x3A5BE8), rgb(0x2B3FC4)], [0, 0.55, 1]),
                       start: CGPoint(x: 512, y: tile.maxY), end: CGPoint(x: 512, y: tile.minY), options: [])
// soft top highlight
ctx.drawRadialGradient(gradient([rgb(0xFFFFFF, 0.22), rgb(0xFFFFFF, 0)]),
                       startCenter: CGPoint(x: 400, y: 900), startRadius: 0,
                       endCenter: CGPoint(x: 400, y: 900), endRadius: 620, options: [])
ctx.restoreGState()

// MARK: Label sheet (Letter proportions, tilted slightly)
let sheetW: CGFloat = 470, sheetH: CGFloat = sheetW * 11 / 8.5
let sheet = CGRect(x: -sheetW / 2, y: -sheetH / 2, width: sheetW, height: sheetH)

ctx.saveGState()
ctx.translateBy(x: 500, y: 520)
ctx.rotate(by: 6 * .pi / 180)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: rgb(0x0B1660, 0.45))
ctx.addPath(CGPath(roundedRect: sheet, cornerWidth: 14, cornerHeight: 14, transform: nil))
ctx.setFillColor(rgb(0xFFFFFF)); ctx.fillPath()
ctx.restoreGState()

// 2 × 4 label slots, each filled with a small "picture"
let cols = 2, rows = 4
let marginX: CGFloat = 30, marginY: CGFloat = 44, gapX: CGFloat = 22, gapY: CGFloat = 20
let lw = (sheetW - 2 * marginX - gapX) / CGFloat(cols)
let lh = (sheetH - 2 * marginY - gapY * CGFloat(rows - 1)) / CGFloat(rows)
let palettes: [[UInt32]] = [[0xFFB547, 0xFF6A3D], [0x4FD1C5, 0x2B8CBE]]

for r in 0..<rows {
    for c in 0..<cols {
        let x = sheet.minX + marginX + CGFloat(c) * (lw + gapX)
        let y = sheet.maxY - marginY - CGFloat(r + 1) * lh - CGFloat(r) * gapY
        let slot = CGRect(x: x, y: y, width: lw, height: lh)
        let p = CGPath(roundedRect: slot, cornerWidth: 16, cornerHeight: 16, transform: nil)
        let pal = palettes[(r + c) % 2]

        ctx.saveGState()
        ctx.addPath(p); ctx.clip()
        ctx.drawLinearGradient(gradient([rgb(pal[0]), rgb(pal[1])]),
                               start: CGPoint(x: slot.minX, y: slot.maxY),
                               end: CGPoint(x: slot.maxX, y: slot.minY), options: [])
        // sun + hills
        ctx.setFillColor(rgb(0xFFFFFF, 0.85))
        ctx.fillEllipse(in: CGRect(x: slot.maxX - lw * 0.32, y: slot.maxY - lh * 0.42,
                                   width: lh * 0.26, height: lh * 0.26))
        ctx.setFillColor(rgb(0xFFFFFF, 0.35))
        let hill = CGMutablePath()
        hill.move(to: CGPoint(x: slot.minX, y: slot.minY))
        hill.addLine(to: CGPoint(x: slot.minX, y: slot.minY + lh * 0.30))
        hill.addQuadCurve(to: CGPoint(x: slot.midX + lw * 0.05, y: slot.minY + lh * 0.18),
                          control: CGPoint(x: slot.minX + lw * 0.25, y: slot.minY + lh * 0.62))
        hill.addQuadCurve(to: CGPoint(x: slot.maxX, y: slot.minY + lh * 0.36),
                          control: CGPoint(x: slot.maxX - lw * 0.2, y: slot.minY + lh * 0.05))
        hill.addLine(to: CGPoint(x: slot.maxX, y: slot.minY))
        hill.closeSubpath()
        ctx.addPath(hill); ctx.fillPath()
        ctx.restoreGState()
    }
}
ctx.restoreGState()

// MARK: Printer badge (bottom-right)
let badge = CGRect(x: 640, y: 150, width: 250, height: 250)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: rgb(0x0B1660, 0.45))
ctx.setFillColor(rgb(0xFFFFFF)); ctx.fillEllipse(in: badge)
ctx.restoreGState()

let ink = rgb(0x2B3FC4)
let cx = badge.midX, cy = badge.midY
ctx.setFillColor(ink)
// printer body
ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 78, y: cy - 22, width: 156, height: 70),
                   cornerWidth: 16, cornerHeight: 16, transform: nil)); ctx.fillPath()
// paper in (top)
ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 48, y: cy + 44, width: 96, height: 38),
                   cornerWidth: 6, cornerHeight: 6, transform: nil)); ctx.fillPath()
// paper out (bottom), white with ink outline
let outRect = CGRect(x: cx - 50, y: cy - 78, width: 100, height: 76)
ctx.setFillColor(rgb(0xFFFFFF))
ctx.addPath(CGPath(roundedRect: outRect, cornerWidth: 6, cornerHeight: 6, transform: nil)); ctx.fillPath()
ctx.setStrokeColor(ink); ctx.setLineWidth(10)
ctx.addPath(CGPath(roundedRect: outRect.insetBy(dx: 5, dy: 5), cornerWidth: 4, cornerHeight: 4, transform: nil))
ctx.strokePath()
ctx.setFillColor(rgb(0xFFB547))
ctx.addPath(CGPath(roundedRect: CGRect(x: cx - 30, y: cy - 58, width: 60, height: 30),
                   cornerWidth: 5, cornerHeight: 5, transform: nil)); ctx.fillPath()
// status light
ctx.setFillColor(rgb(0x4FD1C5)); ctx.fillEllipse(in: CGRect(x: cx + 46, y: cy + 22, width: 14, height: 14))

// MARK: Write
let img = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: img)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")

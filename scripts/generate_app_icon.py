#!/usr/bin/env python3
"""Generate crisp Apple-style stacked-card macOS AppIcon.icns (1024x1024 -> iconutil)."""

from __future__ import annotations

import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RESOURCES = ROOT / "Resources"
RESOURCES.mkdir(parents=True, exist_ok=True)
OUT_ICNS = RESOURCES / "AppIcon.icns"

SWIFT_RENDERER = r'''
import AppKit
import CoreGraphics

let outPath = CommandLine.arguments[1]
let px = 1024
let size = CGSize(width: px, height: px)

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: px,
    pixelsHigh: px,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fatalError("Failed to allocate bitmap")
}

NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = ctx
let cg = ctx.cgContext
cg.setAllowsAntialiasing(true)
cg.setShouldAntialias(true)

func hex(_ s: String, alpha: CGFloat = 1.0) -> NSColor {
    let cleaned = s.replacingOccurrences(of: "#", with: "")
    var v: UInt64 = 0
    Scanner(string: cleaned).scanHexInt64(&v)
    return NSColor(
        srgbRed: CGFloat((v >> 16) & 255) / 255.0,
        green: CGFloat((v >> 8) & 255) / 255.0,
        blue: CGFloat(v & 255) / 255.0,
        alpha: alpha
    )
}

func fillRoundedGradient(_ rect: CGRect, radius: CGFloat, colors: [NSColor], angle: CGFloat) {
    cg.saveGState()
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    path.addClip()
    let grad = NSGradient(colors: colors)!
    grad.draw(in: rect, angle: angle)
    cg.restoreGState()
}

// 1. macOS squircle base (inset 96pt from 1024x1024 canvas per Apple HIG)
let iconRect = CGRect(x: 96, y: 96, width: 832, height: 832)
let iconRadius: CGFloat = 186

// Outer ambient shadow
cg.saveGState()
cg.setShadow(offset: CGSize(width: 0, height: -20), blur: 36, color: NSColor.black.withAlphaComponent(0.32).cgColor)
let shadowPath = NSBezierPath(roundedRect: iconRect, xRadius: iconRadius, yRadius: iconRadius)
hex("#14192B").setFill()
shadowPath.fill()
cg.restoreGState()

// Base gradient background
fillRoundedGradient(
    iconRect,
    radius: iconRadius,
    colors: [hex("#0F1322"), hex("#1C233D"), hex("#263052")],
    angle: 90
)

// Subtle top specular rim on outer squircle
cg.saveGState()
let rimPath = NSBezierPath(roundedRect: iconRect.insetBy(dx: 3, dy: 3), xRadius: iconRadius - 3, yRadius: iconRadius - 3)
rimPath.lineWidth = 4
NSColor.white.withAlphaComponent(0.18).setStroke()
rimPath.stroke()
cg.restoreGState()

// Helper to draw a layered card with drop shadow & top highlight
func drawCard(rect: CGRect, radius: CGFloat, colors: [NSColor], angle: CGFloat, shadowOpacity: CGFloat) {
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: NSColor.black.withAlphaComponent(shadowOpacity).cgColor)
    let p = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    colors.first!.setFill()
    p.fill()
    cg.restoreGState()

    fillRoundedGradient(rect, radius: radius, colors: colors, angle: angle)

    // Soft glass highlight at top edge
    cg.saveGState()
    let inner = NSBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), xRadius: radius - 2, yRadius: radius - 2)
    inner.lineWidth = 3.5
    NSColor.white.withAlphaComponent(0.28).setStroke()
    inner.stroke()
    cg.restoreGState()
}

// 2. Back card (Coral / Rose)
let backCard = CGRect(x: 248, y: 500, width: 528, height: 290)
drawCard(
    rect: backCard,
    radius: 56,
    colors: [hex("#FF3B6B"), hex("#FF7A50")],
    angle: 35,
    shadowOpacity: 0.28
)

// 3. Middle card (Emerald / Teal)
let midCard = CGRect(x: 214, y: 386, width: 596, height: 320)
drawCard(
    rect: midCard,
    radius: 62,
    colors: [hex("#0B8F6A"), hex("#10C08B"), hex("#34D399")],
    angle: 35,
    shadowOpacity: 0.34
)

// 4. Front card (Vivid Apple Blue / Indigo)
let frontCard = CGRect(x: 180, y: 214, width: 664, height: 392)
drawCard(
    rect: frontCard,
    radius: 72,
    colors: [hex("#1D4ED8"), hex("#2E7CF6"), hex("#6366F1")],
    angle: 30,
    shadowOpacity: 0.42
)

// Subtle diagonal gloss sheen on front card
cg.saveGState()
let frontClip = NSBezierPath(roundedRect: frontCard, xRadius: 72, yRadius: 72)
frontClip.addClip()
let sheen = NSGradient(colors: [NSColor.white.withAlphaComponent(0.24), NSColor.white.withAlphaComponent(0.0)])!
sheen.draw(in: CGRect(x: frontCard.minX, y: frontCard.midY, width: frontCard.width, height: frontCard.height * 0.55), angle: -90)
cg.restoreGState()

// Minimalist subscription UI glyphs on front card:
// Top-left rounded badge square
let chipRect = CGRect(x: frontCard.minX + 58, y: frontCard.maxY - 144, width: 88, height: 88)
let chipPath = NSBezierPath(roundedRect: chipRect, xRadius: 24, yRadius: 24)
NSColor.white.withAlphaComponent(0.95).setFill()
chipPath.fill()

// Accent dot inside chip
let dotRect = CGRect(x: chipRect.midX - 20, y: chipRect.midY - 20, width: 40, height: 40)
let dotPath = NSBezierPath(ovalIn: dotRect)
hex("#2E7CF6").setFill()
dotPath.fill()

// Top-right status pill
let pillRect = CGRect(x: frontCard.maxX - 216, y: frontCard.maxY - 122, width: 158, height: 44)
let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: 22, yRadius: 22)
NSColor.white.withAlphaComponent(0.26).setFill()
pillPath.fill()

// Bottom-left primary bar (price readout silhouette)
let bar1 = CGRect(x: frontCard.minX + 58, y: frontCard.minY + 120, width: 320, height: 44)
NSColor.white.withAlphaComponent(0.95).setFill()
NSBezierPath(roundedRect: bar1, xRadius: 22, yRadius: 22).fill()

// Bottom-left secondary bar (subtitle silhouette)
let bar2 = CGRect(x: frontCard.minX + 58, y: frontCard.minY + 60, width: 204, height: 28)
NSColor.white.withAlphaComponent(0.50).setFill()
NSBezierPath(roundedRect: bar2, xRadius: 14, yRadius: 14).fill()

// Bottom-right renewal circle indicator
let ringRect = CGRect(x: frontCard.maxX - 134, y: frontCard.minY + 64, width: 76, height: 76)
let ringPath = NSBezierPath(ovalIn: ringRect)
ringPath.lineWidth = 12
NSColor.white.withAlphaComponent(0.88).setStroke()
ringPath.stroke()

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("Failed to encode PNG")
}
try png.write(to: URL(fileURLWithPath: outPath))
'''


def main() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        swift_file = tmp_dir / "render_icon.swift"
        base_png = tmp_dir / "icon_1024.png"
        iconset_dir = tmp_dir / "AppIcon.iconset"
        iconset_dir.mkdir()

        swift_file.write_text(SWIFT_RENDERER, encoding="utf-8")
        subprocess.run(["swift", str(swift_file), str(base_png)], check=True)

        sizes = [
            (16, "icon_16x16.png"),
            (32, "icon_16x16@2x.png"),
            (32, "icon_32x32.png"),
            (64, "icon_32x32@2x.png"),
            (128, "icon_128x128.png"),
            (256, "icon_128x128@2x.png"),
            (256, "icon_256x256.png"),
            (512, "icon_256x256@2x.png"),
            (512, "icon_512x512.png"),
            (1024, "icon_512x512@2x.png"),
        ]
        for sz, name in sizes:
            dst = iconset_dir / name
            if sz == 1024:
                shutil.copy2(base_png, dst)
            else:
                subprocess.run(
                    ["sips", "-z", str(sz), str(sz), str(base_png), "--out", str(dst)],
                    check=True,
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                )

        subprocess.run(["iconutil", "-c", "icns", str(iconset_dir), "-o", str(OUT_ICNS)], check=True)
        print(f"Generated {OUT_ICNS} ({OUT_ICNS.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

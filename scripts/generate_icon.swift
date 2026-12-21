import Cocoa

// 绘制 StageShield 原创品牌高清 Retina 图标（深海蓝背景 + 翡翠绿舞台隐私护盾）
let outputIconsetPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset"
let iconsetURL = URL(fileURLWithPath: outputIconsetPath, isDirectory: true)
try? FileManager.default.createDirectory(at: iconsetURL, withIntermediateDirectories: true)

func drawIcon(pixelSize: Int) -> Data? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
        NSGraphicsContext.current = ctx
        let s = CGFloat(pixelSize)
        let pad = s * 0.08
        let rect = NSRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
        let radius = rect.width * 0.225
        let bgPath = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)

        let gradient = NSGradient(colors: [
            NSColor(srgbRed: 0.07, green: 0.12, blue: 0.22, alpha: 1.0),
            NSColor(srgbRed: 0.02, green: 0.04, blue: 0.09, alpha: 1.0)
        ])
        gradient?.draw(in: bgPath, angle: -90)

        // 绘制护盾轮廓 (Shield)
        let cx = rect.midX
        let topY = rect.maxY - s * 0.16
        let bottomY = rect.minY + s * 0.15
        let halfW = rect.width * 0.29

        let shield = NSBezierPath()
        shield.move(to: NSPoint(x: cx, y: topY))
        shield.line(to: NSPoint(x: cx + halfW, y: topY - s * 0.09))
        shield.curve(
            to: NSPoint(x: cx, y: bottomY),
            controlPoint1: NSPoint(x: cx + halfW, y: rect.midY - s * 0.06),
            controlPoint2: NSPoint(x: cx + halfW * 0.55, y: bottomY + s * 0.06)
        )
        shield.curve(
            to: NSPoint(x: cx - halfW, y: topY - s * 0.09),
            controlPoint1: NSPoint(x: cx - halfW * 0.55, y: bottomY + s * 0.06),
            controlPoint2: NSPoint(x: cx - halfW, y: rect.midY - s * 0.06)
        )
        shield.close()

        NSColor(srgbRed: 0.16, green: 0.78, blue: 0.54, alpha: 0.20).setFill()
        shield.fill()

        shield.lineWidth = max(2.0, s * 0.042)
        shield.lineJoinStyle = .round
        NSColor(srgbRed: 0.24, green: 0.88, blue: 0.60, alpha: 1.0).setStroke()
        shield.stroke()

        // 护盾内部对勾
        let check = NSBezierPath()
        check.move(to: NSPoint(x: cx - s * 0.10, y: rect.midY + s * 0.01))
        check.line(to: NSPoint(x: cx - s * 0.02, y: rect.midY - s * 0.07))
        check.line(to: NSPoint(x: cx + s * 0.12, y: rect.midY + s * 0.08))
        check.lineWidth = max(2.0, s * 0.044)
        check.lineCapStyle = .round
        check.lineJoinStyle = .round
        NSColor.white.setStroke()
        check.stroke()

        ctx.flushGraphics()
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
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

for (name, px) in specs {
    if let data = drawIcon(pixelSize: px) {
        try? data.write(to: iconsetURL.appendingPathComponent(name))
    }
}

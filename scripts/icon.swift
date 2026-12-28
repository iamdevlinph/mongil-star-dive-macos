import AppKit

// Original compass mark. Render at each Finder size without a source asset.
func icon(size: Int) throws -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    defer { NSGraphicsContext.restoreGraphicsState() }
    let c = context.cgContext
    let unit = CGFloat(size) / 1024
    c.scaleBy(x: unit, y: unit)
    let bg = NSBezierPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), xRadius: 188, yRadius: 188)
    let ink = NSColor(srgbRed: 0.045, green: 0.094, blue: 0.20, alpha: 1)
    let blue = NSColor(srgbRed: 0.035, green: 0.34, blue: 0.46, alpha: 1)
    let mint = NSColor(srgbRed: 0.41, green: 0.98, blue: 0.87, alpha: 1)
    NSGradient(starting: ink, ending: blue)!.draw(in: bg, angle: 50)
    c.translateBy(x: 512, y: 512)
    c.rotate(by: .pi / 5)
    mint.withAlphaComponent(0.6).setStroke()
    let orbit = NSBezierPath(ovalIn: CGRect(x: -368, y: -135, width: 736, height: 270))
    orbit.lineWidth = 19
    orbit.stroke()
    c.rotate(by: -.pi / 5)
    let mark = NSBezierPath()
    mark.move(to: CGPoint(x: 0, y: 328))
    for p in [(-63,71),(-240,0),(-63,-67),(0,-328),(63,-67),(240,0),(63,71)] {
        mark.line(to: CGPoint(x: CGFloat(p.0), y: CGFloat(p.1)))
    }
    mark.close()
    NSGradient(starting: mint, ending: .white)!.draw(in: mark, angle: 90)
    NSColor(srgbRed: 1, green: 0.77, blue: 0.42, alpha: 1).setFill()
    NSBezierPath(ovalIn: CGRect(x: 175, y: 214, width: 78, height: 78)).fill()
    context.flushGraphics()
    return rep.representation(using: .png, properties: [:])!
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for points in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let suffix = scale == 2 ? "@2x" : ""
        let name = "icon_\(points)x\(points)\(suffix).png"
        try icon(size: points * scale).write(to: folder.appendingPathComponent(name))
    }
}

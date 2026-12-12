// Tab private build: draws the app icon and menubar icon with the macOS Tab-key symbol (⇥), black and white.
// Run from the repo root: swift scripts/tab/make_icons.swift
// Writes resources/icons/app/app.png (1024x1024) and resources/icons/menubar/menubar-0.pdf (22x22pt template).
import AppKit

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: 1)
}

/// The macOS Tab-key symbol (⇥), same as `NateayTheme.tabSymbol` in the app.
func tabSymbol(pointSize: CGFloat, color: NSColor) -> NSImage {
    let configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .semibold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
    return NSImage(systemSymbolName: "arrow.right.to.line", accessibilityDescription: "Tab")!.withSymbolConfiguration(configuration)!
}

func drawCentered(_ image: NSImage, in box: CGRect) {
    image.draw(in: CGRect(x: box.midX - image.size.width / 2, y: box.midY - image.size.height / 2, width: image.size.width, height: image.size.height))
}

func appIcon(_ path: String) {
    let size = 1024
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = graphics
    let ctx = graphics.cgContext
    // macOS icon grid: an 824pt body inset 100pt, continuous-looking corners.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: CGColor(gray: 0, alpha: 0.45))
    ctx.addPath(bodyPath)
    ctx.setFillColor(color(0x000000))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(CGPath(roundedRect: body.insetBy(dx: 2, dy: 2), cornerWidth: 183, cornerHeight: 183, transform: nil))
    ctx.setStrokeColor(color(0x2a2a2a))
    ctx.setLineWidth(4)
    ctx.strokePath()
    drawCentered(tabSymbol(pointSize: 400, color: NSColor(srgbRed: 0.957, green: 0.957, blue: 0.957, alpha: 1)), in: body)
    NSGraphicsContext.current = nil
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

func menubarIcon(_ path: String) {
    var box = CGRect(x: 0, y: 0, width: 22, height: 22)
    let ctx = CGContext(URL(fileURLWithPath: path) as CFURL, mediaBox: &box, nil)!
    // Drawing a symbol straight into a PDF context gives a solid black rectangle (Quartz emits an image mask plus a
    // rectangle fill that paints over it), so the symbol is rendered as a 3x bitmap first and that goes in the PDF.
    let scale = 3
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 22 * scale, pixelsHigh: 22 * scale, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    drawCentered(tabSymbol(pointSize: CGFloat(15 * scale), color: .black), in: CGRect(x: 0, y: 0, width: 22 * scale, height: 22 * scale))
    NSGraphicsContext.current = nil
    ctx.beginPDFPage(nil)
    ctx.draw(rep.cgImage!, in: box)
    ctx.endPDFPage()
    ctx.closePDF()
}

appIcon("resources/icons/app/app.png")
menubarIcon("resources/icons/menubar/menubar-0.pdf")
print("wrote resources/icons/app/app.png and resources/icons/menubar/menubar-0.pdf")

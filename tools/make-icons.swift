// Renders the PNG icons for the site from the same logo as assets/generated/icons/favicon.svg:
// apple-touch-icon.png (180×180), logo-512.png (the tile with transparent corners, for use in other products)
// and og-image.png (1200×630 share image with the studio name and languages).
// Usage: swift tools/make-icons.swift assets/generated/icons
import AppKit
import CoreText

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

func hex(_ s: String, _ a: CGFloat = 1) -> CGColor {
    var v: UInt64 = 0
    Scanner(string: String(s.dropFirst())).scanHexInt64(&v)
    return CGColor(colorSpace: cs, components: [CGFloat((v >> 16) & 255) / 255, CGFloat((v >> 8) & 255) / 255, CGFloat(v & 255) / 255, a])!
}

/// Sun mark in the 64-unit grid of favicon.svg: a disc of radius 9.5 and sixteen tapered rays,
/// long and short in turn (rays start at radius 13.5)
func sunPath() -> CGPath {
    let p = CGMutablePath()
    p.addEllipse(in: CGRect(x: 22.5, y: 22.5, width: 19, height: 19))
    for i in 0..<16 {
        let a = CGFloat(i) * .pi / 8 - .pi / 2
        let (tip, half): (CGFloat, CGFloat) = i % 2 == 0 ? (25, 1.9) : (20, 1.4)
        let (px, py) = (-sin(a), cos(a))
        let (bx, by) = (32 + 13.5 * cos(a), 32 + 13.5 * sin(a))
        p.move(to: CGPoint(x: bx + px * half, y: by + py * half))
        p.addLine(to: CGPoint(x: 32 + tip * cos(a), y: 32 + tip * sin(a)))
        p.addLine(to: CGPoint(x: bx - px * half, y: by - py * half))
        p.closeSubpath()
    }
    return p
}

func grad(_ stops: [(CGFloat, String, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: stops.map { hex($0.1, $0.2) } as CFArray, locations: stops.map { $0.0 })!
}
// Same gradients as favicon.svg: polished gold, lacquered navy, halo, disc highlight, top gloss, lit edge
let gold = grad([(0, "#fff6d5", 1), (0.22, "#f0cd7a", 1), (0.48, "#a8732a", 1), (0.68, "#f6dc95", 1), (0.84, "#d9a84f", 1), (1, "#9c6a24", 1)])
let navy = grad([(0, "#222c47", 1), (1, "#0a0e18", 1)])
let halo = grad([(0, "#f0cd7a", 0.28), (1, "#f0cd7a", 0)])
let spec = grad([(0, "#ffffff", 0.9), (0.35, "#ffffff", 0.22), (1, "#ffffff", 0)])
let gloss = grad([(0, "#ffffff", 0.2), (1, "#ffffff", 0)])
let edge = grad([(0, "#f6dc95", 0.95), (0.5, "#e2b35e", 0.3), (1, "#f6dc95", 0.65)])

/// Logo tile with its bottom-left corner at o and side length size. With rounded false the tile fills
/// the square and has no edge line (for iOS, which rounds the corners itself).
func logo(_ ctx: CGContext, _ o: CGPoint, _ size: CGFloat, rounded: Bool = true) {
    let k = size / 64
    ctx.saveGState()
    // Flip into the SVG's top-down 64-unit grid
    ctx.translateBy(x: o.x, y: o.y + size)
    ctx.scaleBy(x: k, y: -k)
    let box = CGRect(x: 0, y: 0, width: 64, height: 64)
    let ext: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    if rounded { ctx.addPath(CGPath(roundedRect: box, cornerWidth: 15, cornerHeight: 15, transform: nil)); ctx.clip() }
    ctx.drawLinearGradient(navy, start: .zero, end: CGPoint(x: 0, y: 64), options: ext)
    let c = CGPoint(x: 32, y: 32)
    ctx.drawRadialGradient(halo, startCenter: c, startRadius: 0, endCenter: c, endRadius: 28, options: [])
    // Gold sun, then a white highlight on the upper left of the disc
    ctx.saveGState()
    ctx.addPath(sunPath()); ctx.clip()
    ctx.drawLinearGradient(gold, start: CGPoint(x: 6.5, y: 6.5), end: CGPoint(x: 57.5, y: 57.5), options: ext)
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: 22.5, y: 22.5, width: 19, height: 19)); ctx.clip()
    let hc = CGPoint(x: 22.5 + 19 * 0.36, y: 22.5 + 19 * 0.3)
    ctx.drawRadialGradient(spec, startCenter: hc, startRadius: 0, endCenter: hc, endRadius: 19 * 0.7, options: [])
    ctx.restoreGState()
    // Gloss over the top of the tile
    ctx.saveGState()
    let g = CGMutablePath()
    g.move(to: CGPoint(x: 0, y: 25)); g.addLine(to: CGPoint(x: 0, y: 0)); g.addLine(to: CGPoint(x: 64, y: 0)); g.addLine(to: CGPoint(x: 64, y: 25))
    g.addQuadCurve(to: CGPoint(x: 0, y: 25), control: CGPoint(x: 32, y: 35)); g.closeSubpath()
    ctx.addPath(g); ctx.clip()
    ctx.drawLinearGradient(gloss, start: .zero, end: CGPoint(x: 0, y: 30), options: [])
    ctx.restoreGState()
    // Edge line, bright at the top and bottom
    if rounded {
        ctx.addPath(CGPath(roundedRect: box.insetBy(dx: 0.5, dy: 0.5), cornerWidth: 14.5, cornerHeight: 14.5, transform: nil))
        ctx.setLineWidth(1); ctx.replacePathWithStrokedPath(); ctx.clip()
        ctx.drawLinearGradient(edge, start: .zero, end: CGPoint(x: 0, y: 64), options: [])
    }
    ctx.restoreGState()
}

func render(_ w: Int, _ h: Int, _ name: String, _ draw: (CGContext) -> Void) {
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(ctx)
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
    print("wrote \(outDir)/\(name)")
}

func text(_ ctx: CGContext, _ s: String, _ font: String, _ size: CGFloat, _ color: CGColor, _ at: CGPoint) {
    let f = CTFontCreateWithName(font as CFString, size, nil)
    let attr = NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): f, NSAttributedString.Key(kCTForegroundColorAttributeName as String): color])
    let line = CTLineCreateWithAttributedString(attr)
    ctx.textPosition = at
    CTLineDraw(line, ctx)
}

// Home-screen icon: the logo filling the square (iOS rounds the corners itself)
render(180, 180, "apple-touch-icon.png") { ctx in
    logo(ctx, .zero, 180, rounded: false)
}

// Logo tile with transparent corners, for the studio credit in other products (apps, games)
render(512, 512, "logo-512.png") { ctx in
    logo(ctx, .zero, 512)
}

// Share image: warm background, glow, logo on the left, studio name and tagline on the right
render(1200, 630, "og-image.png") { ctx in
    ctx.setFillColor(hex("#fbf6ee")); ctx.fill(CGRect(x: 0, y: 0, width: 1200, height: 630))
    let glow = CGGradient(colorsSpace: cs, colors: [hex("#e2b35e", 0.35), hex("#e2b35e", 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 250, y: 315), startRadius: 0, endCenter: CGPoint(x: 250, y: 315), endRadius: 300, options: [])
    logo(ctx, CGPoint(x: 160, y: 225), 180)
    text(ctx, "Helios Studio", "Avenir Next Heavy", 92, hex("#1c2333"), CGPoint(x: 470, y: 330))
    text(ctx, "Games · Apps · Custom commissions", "Avenir Next Demi Bold", 36, hex("#5d6577"), CGPoint(x: 474, y: 264))
    text(ctx, "English · 日本語 · 繁體中文", "Avenir Next Demi Bold", 30, hex("#a8732a"), CGPoint(x: 474, y: 212))
}

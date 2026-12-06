// Renders the promo video for the wedding invitation site, the other half of the wedding set with the party app.
// One 1280×720 H.264 MP4 with AAC audio (33.5 s) plus a poster JPEG per language.
// It shares its look, logo intro, outro and encoder with tools/make-promo.swift (those parts are copied from it).
//
// Inputs (tools/capture-invite.swift, run on the demo copy from tools/make-invite-demo.py, so every screen shows sample data):
//   <shots>/<lang>/title.jpg, envelope/NNNN.jpg, gallery/NNNN.jpg, page.jpg, page.json
//   <wav>  soundtrack from "swift tools/make-promo-music.swift <wav> -invite" (optional, "-audio <wav>")
// Usage: swift tools/make-invite-promo.swift <en|ja|zh> <shots dir> assets/generated/video -audio <wav>
import AppKit
import AVFoundation
import CoreText

let args = CommandLine.arguments
let lang = args.count > 1 ? args[1] : "en"
let shotDir = "\(args.count > 2 ? args[2] : "invite-shots")/\(lang)"
let outDir = args.count > 3 ? args[3] : "assets/generated/video"

let W = 1280, H = 720, FPS: Int32 = 30
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

// --- Texts per language ---
/// What the phone shows: a captured frame sequence, or a camera move down the full page (CSS px of the viewport top)
enum Screen { case frames(String, delay: Double), pan(from: String, to: String) }
struct Feature { let screen: Screen; let dur: Double; let title: String; let line: String }
struct Copy {
    let title: String, tagline: String, features: [Feature]
    let outro1: String, outro2: String
    let serif: String, bold: String, regular: String
}

// Screens and durations are the same in every language; the six features fill bars 0-9 of the music with the title card
let SCREENS: [(Screen, Double)] = [
    (.frames("envelope", delay: 0.3), 5.0), (.pan(from: "hero", to: "heroEnd"), 3.2), (.frames("gallery", delay: 0), 3.4),
    (.pan(from: "venue", to: "venueEnd"), 3.4), (.pan(from: "rsvp", to: "rsvpEnd"), 3.4), (.pan(from: "set", to: "setEnd"), 3.2)
]
func features(_ t: [(String, String)]) -> [Feature] { zip(SCREENS, t).map { Feature(screen: $0.0, dur: $0.1, title: $1.0, line: $1.1) } }

let COPY: [String: Copy] = [
    "en": Copy(title: "Wedding Invitation Site", tagline: "An invitation guests open like a real envelope",
               features: features([
                   ("Tap the wax seal", "The envelope opens, confetti flies and the card turns over to show the couple's names."),
                   ("Names, date and a countdown", "The date in both the Western and the lunar calendar, with a live countdown to the day."),
                   ("Your story in photos", "Swipe through a polaroid gallery of your favourite moments."),
                   ("Venue, access and calendar", "Hosts, venue and directions. One tap adds the day to Google or Apple Calendar."),
                   ("RSVP in a minute", "Attendance, guests, meals and baby chairs. Questions follow each answer, and replies go straight to Google Forms."),
                   ("Part of the wedding set", "On the day, the invitation leads guests into the Wedding Party Game Park. Both in three languages.")
               ]),
               outro1: "Make your special day unforgettable.", outro2: "Custom invitations, apps and games by Helios Studio",
               serif: "Baskerville-SemiBold", bold: "AvenirNext-Bold", regular: "AvenirNext-Medium"),
    "ja": Copy(title: "結婚式の招待状サイト", tagline: "本物の封筒のように開く招待状",
               features: features([
                   ("封蝋をタップ", "封筒が開いて紙吹雪が舞い、カードが返ってふたりの名前が現れます。"),
                   ("名前・日付・カウントダウン", "新暦と旧暦の日付に、当日までのカウントダウンを表示します。"),
                   ("写真でたどるふたりの物語", "お気に入りの写真を、ポラロイド風のギャラリーでスワイプ。"),
                   ("会場・アクセス・カレンダー", "両家代表、会場、交通案内。Google・Apple カレンダーへの登録もワンタップ。"),
                   ("出欠の返信は 1 分で", "出欠、人数、食事、ベビーチェア。回答に合わせて質問が変わり、返信は Google フォームに届きます。"),
                   ("結婚式セットのひとつ", "当日は招待状から「結婚式パーティーゲーム」へ。どちらも 3 か国語に対応。")
               ]),
               outro1: "特別な一日を、忘れられない思い出に。", outro2: "招待状・アプリ・ゲームのオーダーメイドは Helios Studio へ",
               serif: "HiraMinProN-W6", bold: "HiraginoSans-W7", regular: "HiraginoSans-W5"),
    "zh": Copy(title: "婚禮邀請函網站", tagline: "像真的信封一樣打開的喜帖",
               features: features([
                   ("點一下封蠟章", "信封打開、囍字紙花飛舞，卡片翻面就是新人的名字。"),
                   ("名字、日期與倒數", "國曆與農曆日期，加上到婚禮當天的即時倒數。"),
                   ("用照片說你們的故事", "拍立得風格的相簿，左右滑動翻閱最愛的時刻。"),
                   ("會場、交通與行事曆", "主婚人、會場與交通資訊，一鍵加入 Google 或 Apple 行事曆。"),
                   ("一分鐘完成回覆", "出席、人數、素食、嬰兒椅，題目會依回答變化，回覆直接送到 Google 表單。"),
                   ("婚禮套組的一部分", "婚禮當天，從喜帖直接進入「婚禮派對遊樂園」。兩者都支援三種語言。")
               ]),
               outro1: "讓你的大日子，成為難忘的回憶。", outro2: "客製化喜帖、App 與遊戲，就找 Helios Studio",
               serif: "STSongti-TC-Bold", bold: "PingFangTC-Semibold", regular: "PingFangTC-Medium")
]
let copy = COPY[lang] ?? COPY["en"]!
let LANGS_LINE = "English · 日本語 · 繁體中文"
let URL_LINE = "helios3381.github.io/Helios-Studio"
let COPYRIGHT = "© 2026 Helios Studios All rights reserved."

// --- Colours: the studio's navy and gold, and the invitation's wine and cream ---
func hex(_ s: String, _ a: CGFloat = 1) -> CGColor {
    var v: UInt64 = 0
    Scanner(string: String(s.dropFirst())).scanHexInt64(&v)
    return CGColor(colorSpace: cs, components: [CGFloat((v >> 16) & 255) / 255, CGFloat((v >> 8) & 255) / 255, CGFloat(v & 255) / 255, a])!
}
func grad(_ stops: [(CGFloat, String, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: cs, colors: stops.map { hex($0.1, $0.2) } as CFArray, locations: stops.map { $0.0 })!
}
let INK = hex("#1c2333"), MUTED = hex("#5d6577"), WINE = hex("#8f1738"), GOLD = hex("#e2b35e"), GOLD_DK = hex("#a8732a"), CREAM = hex("#fbf3e6")
let goldG = grad([(0, "#fff6d5", 1), (0.22, "#f0cd7a", 1), (0.48, "#a8732a", 1), (0.68, "#f6dc95", 1), (0.84, "#d9a84f", 1), (1, "#9c6a24", 1)])
let goldText = grad([(0, "#fff1c2", 1), (0.45, "#f0cd7a", 1), (0.7, "#c8913a", 1), (1, "#f6dc95", 1)])
let navyG = grad([(0, "#222c47", 1), (1, "#0a0e18", 1)])
let haloG = grad([(0, "#f0cd7a", 0.28), (1, "#f0cd7a", 0)])
let specG = grad([(0, "#ffffff", 0.9), (0.35, "#ffffff", 0.22), (1, "#ffffff", 0)])
let glossG = grad([(0, "#ffffff", 0.2), (1, "#ffffff", 0)])
let edgeG = grad([(0, "#f6dc95", 0.95), (0.5, "#e2b35e", 0.3), (1, "#f6dc95", 0.65)])
let sweepG = grad([(0, "#ffffff", 0), (0.5, "#ffffff", 0.35), (1, "#ffffff", 0)])
let EXT: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

// --- Helpers ---
func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func smooth(_ e0: Double, _ e1: Double, _ x: Double) -> Double { let t = clamp((x - e0) / (e1 - e0)); return t * t * (3 - 2 * t) }
func ease(_ x: Double) -> Double { let t = clamp(x); return 1 - pow(1 - t, 3) }
func easeInOut(_ x: Double) -> Double { let t = clamp(x); return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }
/// 0→1 over [a, a+d] with ease-out, used for fade/slide-ins
func prog(_ t: Double, _ a: Double, _ d: Double = 0.6) -> Double { ease((t - a) / d) }
func roundRect(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }

func loadImage(_ path: String) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

func font(_ name: String, _ size: CGFloat) -> CTFont { CTFontCreateWithName(name as CFString, size, nil) }

/// Draws wrapped text with its top edge at `top` (CG coordinates) and returns the height used, so lines can stack
@discardableResult
func textTop(_ ctx: CGContext, _ s: String, _ fontName: String, _ size: CGFloat, _ color: CGColor, x: CGFloat, top: CGFloat, width: CGFloat,
             align: CTTextAlignment = .left, alpha: CGFloat = 1, lineSpacing: CGFloat = 1.15) -> CGFloat {
    var al = align, mult = lineSpacing
    let ps = withUnsafeBytes(of: &al) { a in withUnsafeBytes(of: &mult) { m -> CTParagraphStyle in
        var settings = [CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: a.baseAddress!),
                        CTParagraphStyleSetting(spec: .lineHeightMultiple, valueSize: MemoryLayout<CGFloat>.size, value: m.baseAddress!)]
        return CTParagraphStyleCreate(&settings, 2)
    } }
    let attr = NSAttributedString(string: s, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font(fontName, size),
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTParagraphStyleAttributeName as String): ps
    ])
    let fs = CTFramesetterCreateWithAttributedString(attr)
    let h = ceil(CTFramesetterSuggestFrameSizeWithConstraints(fs, CFRange(location: 0, length: 0), nil, CGSize(width: width, height: .greatestFiniteMagnitude), nil).height) + 4
    guard alpha > 0.001 else { return h }
    let frame = CTFramesetterCreateFrame(fs, CFRange(location: 0, length: 0), CGPath(rect: CGRect(x: x, y: top - h, width: width, height: h), transform: nil), nil)
    ctx.saveGState(); ctx.setAlpha(alpha); ctx.textMatrix = .identity
    CTFrameDraw(frame, ctx)
    ctx.restoreGState()
    return h
}

/// One line of text filled with the gold gradient, centred on `cx` with its baseline at `y`
func goldLine(_ ctx: CGContext, _ s: String, _ fontName: String, _ size: CGFloat, cx: CGFloat, y: CGFloat, alpha: CGFloat, tracking: CGFloat = 0) {
    guard alpha > 0.001 else { return }
    let attr = NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font(fontName, size),
                                                           NSAttributedString.Key(kCTKernAttributeName as String): tracking])
    let line = CTLineCreateWithAttributedString(attr)
    let w = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil)) - tracking
    let x0 = cx - w / 2
    let path = CGMutablePath()
    for run in CTLineGetGlyphRuns(line) as! [CTRun] {
        let runFont = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
        let n = CTRunGetGlyphCount(run)
        var glyphs = [CGGlyph](repeating: 0, count: n), pos = [CGPoint](repeating: .zero, count: n)
        CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
        CTRunGetPositions(run, CFRange(location: 0, length: 0), &pos)
        for i in 0..<n {
            if let gp = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) {
                path.addPath(gp, transform: CGAffineTransform(translationX: x0 + pos[i].x, y: y + pos[i].y))
            }
        }
    }
    ctx.saveGState(); ctx.setAlpha(alpha)
    ctx.setShadow(offset: CGSize(width: 0, height: -3), blur: 14, color: hex("#000000", 0.45))
    ctx.addPath(path); ctx.setFillColor(GOLD); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(path); ctx.clip()
    ctx.drawLinearGradient(goldText, start: CGPoint(x: 0, y: y + size * 0.8), end: CGPoint(x: 0, y: y - size * 0.15), options: EXT)
    ctx.restoreGState()
}

// --- Studio logo (same design as assets/generated/icons/favicon.svg) ---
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

/// Logo tile centred on c with side `size`; `sweep` (0…1) runs a light band across it
func logo(_ ctx: CGContext, _ c: CGPoint, _ size: CGFloat, alpha: CGFloat, sweep: Double = -1) {
    guard alpha > 0.001 else { return }
    let k = size / 64
    ctx.saveGState(); ctx.setAlpha(alpha)
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: hex("#000000", 0.5))
    ctx.addPath(roundRect(CGRect(x: c.x - size / 2, y: c.y - size / 2, width: size, height: size), 15 * k)); ctx.setFillColor(hex("#0a0e18")); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.translateBy(x: c.x - size / 2, y: c.y + size / 2)
    ctx.scaleBy(x: k, y: -k)
    let box = CGRect(x: 0, y: 0, width: 64, height: 64)
    ctx.addPath(roundRect(box, 15)); ctx.clip()
    ctx.drawLinearGradient(navyG, start: .zero, end: CGPoint(x: 0, y: 64), options: EXT)
    let m = CGPoint(x: 32, y: 32)
    ctx.drawRadialGradient(haloG, startCenter: m, startRadius: 0, endCenter: m, endRadius: 28, options: [])
    ctx.saveGState(); ctx.addPath(sunPath()); ctx.clip()
    ctx.drawLinearGradient(goldG, start: CGPoint(x: 6.5, y: 6.5), end: CGPoint(x: 57.5, y: 57.5), options: EXT)
    ctx.restoreGState()
    ctx.saveGState(); ctx.addEllipse(in: CGRect(x: 22.5, y: 22.5, width: 19, height: 19)); ctx.clip()
    let hc = CGPoint(x: 22.5 + 19 * 0.36, y: 22.5 + 19 * 0.3)
    ctx.drawRadialGradient(specG, startCenter: hc, startRadius: 0, endCenter: hc, endRadius: 19 * 0.7, options: [])
    ctx.restoreGState()
    ctx.saveGState()
    let g = CGMutablePath()
    g.move(to: CGPoint(x: 0, y: 25)); g.addLine(to: .zero); g.addLine(to: CGPoint(x: 64, y: 0)); g.addLine(to: CGPoint(x: 64, y: 25))
    g.addQuadCurve(to: CGPoint(x: 0, y: 25), control: CGPoint(x: 32, y: 35)); g.closeSubpath()
    ctx.addPath(g); ctx.clip()
    ctx.drawLinearGradient(glossG, start: .zero, end: CGPoint(x: 0, y: 30), options: [])
    ctx.restoreGState()
    if sweep >= 0 && sweep <= 1 {
        // A slanted band from off the left edge to off the right edge
        let x = CGFloat(-40 + 144 * easeInOut(sweep))
        ctx.saveGState()
        ctx.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.45, d: 1, tx: 14, ty: 0))
        ctx.drawLinearGradient(sweepG, start: CGPoint(x: x, y: 0), end: CGPoint(x: x + 22, y: 0), options: [])
        ctx.restoreGState()
    }
    ctx.addPath(roundRect(box.insetBy(dx: 0.5, dy: 0.5), 14.5))
    ctx.setLineWidth(1); ctx.replacePathWithStrokedPath(); ctx.clip()
    ctx.drawLinearGradient(edgeG, start: .zero, end: CGPoint(x: 0, y: 64), options: [])
    ctx.restoreGState()
}

// --- Backgrounds ---
/// Studio scenes: lacquered navy with a slow gold glow and drifting specks
func navyBackground(_ ctx: CGContext, _ t: Double) {
    ctx.drawLinearGradient(navyG, start: CGPoint(x: 0, y: CGFloat(H)), end: .zero, options: [])
    let gx = 640 + 60 * sin(t * 0.35), gy = 380 + 30 * cos(t * 0.3)
    let glow = grad([(0, "#e2b35e", 0.22), (1, "#e2b35e", 0)])
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: gx, y: gy), startRadius: 0, endCenter: CGPoint(x: gx, y: gy), endRadius: 520, options: [])
    for i in 0..<26 {
        let seed = Double(i) * 12.9898
        let x = (sin(seed) * 43758.5453).truncatingRemainder(dividingBy: 1)
        let sp = 8 + 14 * abs(cos(seed * 1.7))
        let y = (abs(cos(seed * 3.1)) * Double(H) + t * sp).truncatingRemainder(dividingBy: Double(H))
        let r = 1 + 1.6 * abs(sin(seed * 2.3))
        let a = 0.15 + 0.35 * abs(sin(t * 1.3 + seed))
        ctx.setFillColor(hex("#f6dc95", CGFloat(a)))
        ctx.fillEllipse(in: CGRect(x: abs(x) * Double(W) - r, y: y - r, width: 2 * r, height: 2 * r))
    }
}

/// App scenes: warm cream and blush, a drifting gold glow and a few soft petals
func creamBackground(_ ctx: CGContext, _ t: Double) {
    let g = grad([(0, "#fbf6ee", 1), (1, "#f6e1e1", 1)])
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: CGFloat(H)), end: CGPoint(x: CGFloat(W), y: 0), options: [])
    let gx = 940 + 40 * sin(t * 0.4), gy = 400 + 30 * cos(t * 0.3)
    let glow = grad([(0, "#e2b35e", 0.26), (1, "#e2b35e", 0)])
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: gx, y: gy), startRadius: 0, endCenter: CGPoint(x: gx, y: gy), endRadius: 470, options: [])
    for i in 0..<12 {
        let seed = Double(i) * 7.31
        let x = Double(W) * (0.05 + 0.9 * abs(sin(seed * 1.9)))
        let y = Double(H) + 40 - (t * (14 + 10 * abs(cos(seed))) + abs(sin(seed * 2.7)) * Double(H + 80)).truncatingRemainder(dividingBy: Double(H + 80))
        let r = 3 + 4 * abs(sin(seed * 3.3))
        ctx.saveGState()
        ctx.translateBy(x: x + 18 * sin(t * 0.8 + seed), y: y)
        ctx.rotate(by: CGFloat(t * 0.6 + seed))
        ctx.setFillColor(hex("#e8a0b0", 0.28))
        ctx.fillEllipse(in: CGRect(x: -r, y: -r * 0.6, width: 2 * r, height: 1.2 * r))
        ctx.restoreGState()
    }
}

// --- Devices ---
/// Phone with a screenshot; `center` is the phone centre, `h` its height
func phone(_ ctx: CGContext, _ img: CGImage, center: CGPoint, h: CGFloat, alpha: CGFloat) {
    guard alpha > 0.001 else { return }
    let w = h * 0.485
    let r = CGRect(x: center.x - w / 2, y: center.y - h / 2, width: w, height: h)
    ctx.saveGState(); ctx.setAlpha(alpha)
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: hex("#3c1a10", 0.35))
    ctx.addPath(roundRect(r, w * 0.15)); ctx.setFillColor(hex("#151a26")); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    // Thin gold rim
    ctx.saveGState()
    ctx.addPath(roundRect(r.insetBy(dx: 1, dy: 1), w * 0.15 - 1)); ctx.setLineWidth(2); ctx.replacePathWithStrokedPath(); ctx.clip()
    ctx.drawLinearGradient(edgeG, start: CGPoint(x: 0, y: r.maxY), end: CGPoint(x: 0, y: r.minY), options: [])
    ctx.restoreGState()
    let screen = r.insetBy(dx: w * 0.035, dy: w * 0.035)
    ctx.addPath(roundRect(screen, w * 0.12)); ctx.clip()
    // Fill the screen (top-aligned; a short screenshot is scaled up and centred horizontally)
    let k = max(screen.width / CGFloat(img.width), screen.height / CGFloat(img.height))
    let iw = CGFloat(img.width) * k, ih = CGFloat(img.height) * k
    ctx.interpolationQuality = .high
    ctx.draw(img, in: CGRect(x: screen.midX - iw / 2, y: screen.maxY - ih, width: iw, height: ih))
    ctx.restoreGState()
}


/// Phone showing a window of the tall page image; `top` is the viewport top in CSS px
func phonePage(_ ctx: CGContext, _ img: CGImage, top: Double, scale: Double, center: CGPoint, h: CGFloat, alpha: CGFloat) {
    guard alpha > 0.001 else { return }
    let w = h * 0.485
    let r = CGRect(x: center.x - w / 2, y: center.y - h / 2, width: w, height: h)
    ctx.saveGState(); ctx.setAlpha(alpha)
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: hex("#3c1a10", 0.35))
    ctx.addPath(roundRect(r, w * 0.15)); ctx.setFillColor(hex("#151a26")); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.saveGState()
    ctx.addPath(roundRect(r.insetBy(dx: 1, dy: 1), w * 0.15 - 1)); ctx.setLineWidth(2); ctx.replacePathWithStrokedPath(); ctx.clip()
    ctx.drawLinearGradient(edgeG, start: CGPoint(x: 0, y: r.maxY), end: CGPoint(x: 0, y: r.minY), options: [])
    ctx.restoreGState()
    let screen = r.insetBy(dx: w * 0.035, dy: w * 0.035)
    ctx.addPath(roundRect(screen, w * 0.12)); ctx.clip()
    // The page image is drawn at screen width; moving the camera down moves the image up
    let k = screen.width / CGFloat(img.width)
    let ih = CGFloat(img.height) * k
    ctx.interpolationQuality = .high
    ctx.draw(img, in: CGRect(x: screen.minX, y: screen.maxY + CGFloat(top * scale) * k - ih, width: screen.width, height: ih))
    ctx.restoreGState()
}

// --- Captured screens ---
func frameCount(_ dir: String) -> Int {
    (try? FileManager.default.contentsOfDirectory(atPath: "\(shotDir)/\(dir)").filter { $0.hasSuffix(".jpg") }.count) ?? 0
}
func frame(_ dir: String, _ t: Double) -> CGImage {
    let n = frameCount(dir)
    guard n > 0 else { fatalError("missing frames in \(shotDir)/\(dir)") }
    let i = min(n - 1, max(0, Int(t * Double(FPS))))
    guard let img = loadImage(String(format: "%@/%@/%04d.jpg", shotDir, dir, i)) else { fatalError("bad frame \(dir) \(i)") }
    return img
}
guard let titleShot = loadImage("\(shotDir)/title.jpg"), let pageImg = loadImage("\(shotDir)/page.jpg"),
      let pageData = FileManager.default.contents(atPath: "\(shotDir)/page.json"),
      let page = try? JSONSerialization.jsonObject(with: pageData) as? [String: Double] else { fatalError("missing captures in \(shotDir)") }
func pageValue(_ k: String) -> Double { guard let v = page[k] else { fatalError("page.json has no \(k)") }; return v }
let VIEW = pageValue("viewport"), maxTop = pageValue("height") - VIEW
/// Camera stops for the page moves (viewport top in CSS px)
let STOPS: [String: Double] = [
    "hero": 0, "heroEnd": min(maxTop, pageValue("gallery") - VIEW - 20),
    "venue": pageValue("calendar") - 30, "venueEnd": pageValue("buttons") + 30 - VIEW,
    "rsvp": pageValue("form") - 20, "rsvpEnd": pageValue("formEnd") + 20 - VIEW,
    "set": pageValue("formEnd") - 520, "setEnd": maxTop
].mapValues { min(maxTop, max(0, $0)) }

// --- Timeline ---
let INTRO = 2.7, TITLE = 4.2, OUTRO = 5.0, FADE = 0.45
let featStart = INTRO + TITLE
let featStarts = copy.features.indices.map { i in featStart + copy.features[..<i].reduce(0) { $0 + $1.dur } }
let outroStart = featStart + copy.features.reduce(0) { $0 + $1.dur }
let total = outroStart + OUTRO

func sceneAlpha(_ t: Double, _ start: Double, _ dur: Double) -> CGFloat {
    CGFloat(min(clamp((t - start) / FADE), clamp((start + dur - t) / FADE)))
}

/// Timed to the logo sting (Jumpman IntroSplash): emblem from 0.15 s, settled by 0.58 s, light sweep at 1.05 s, fade 2.2-2.7 s
func drawIntro(_ ctx: CGContext, _ t: Double, _ a: CGFloat) {
    let p = prog(t, 0.15, 0.43)
    logo(ctx, CGPoint(x: 640, y: 410 + 12 * (1 - p)), 132 * CGFloat(0.9 + 0.1 * p), alpha: a * CGFloat(p), sweep: (t - 1.05) / 0.8)
    goldLine(ctx, "Helios Studio", "AvenirNext-DemiBold", 54, cx: 640, y: 248, alpha: a * CGFloat(prog(t, 0.6)), tracking: 1)
}

func drawTitle(_ ctx: CGContext, _ t: Double, _ a: CGFloat) {
    let p = prog(t, 0.15), q = prog(t, 0.55)
    let th = textTop(ctx, copy.title, copy.serif, lang == "en" ? 56 : 58, WINE, x: 96 - 30 * CGFloat(1 - p), top: 470, width: 640, alpha: a * CGFloat(p), lineSpacing: 1.05)
    let gh = textTop(ctx, copy.tagline, copy.regular, 27, INK, x: 98, top: 470 - th - 16, width: 600, alpha: a * CGFloat(q))
    // Gold rule growing from the left
    ctx.saveGState(); ctx.setAlpha(a * CGFloat(q))
    let rule = CGRect(x: 98, y: 470 - th - 16 - gh - 26, width: 120 * CGFloat(prog(t, 0.7, 0.8)), height: 4)
    ctx.addRect(rule); ctx.clip()
    ctx.drawLinearGradient(goldG, start: CGPoint(x: 98, y: 0), end: CGPoint(x: 218, y: 0), options: EXT)
    ctx.restoreGState()
    let float = 6 * sin(t * 1.4)
    phone(ctx, titleShot, center: CGPoint(x: 960, y: 360 - 70 * CGFloat(1 - prog(t, 0.2, 0.9)) + CGFloat(float)), h: 620, alpha: a * CGFloat(prog(t, 0.2)))
}

func drawFeature(_ ctx: CGContext, _ t: Double, _ a: CGFloat, _ i: Int) {
    let f = copy.features[i]
    let p = prog(t, 0.15), q = prog(t, 0.45)
    // Step number in a gold coin
    let n = CGRect(x: 96, y: 452, width: 58, height: 58)
    ctx.saveGState(); ctx.setAlpha(a * CGFloat(p))
    ctx.addEllipse(in: n); ctx.clip()
    ctx.drawLinearGradient(goldG, start: CGPoint(x: n.minX, y: n.maxY), end: CGPoint(x: n.maxX, y: n.minY), options: EXT)
    ctx.restoreGState()
    textTop(ctx, String(format: "%02d", i + 1), "AvenirNext-Bold", 24, hex("#5a1a10"), x: n.minX, top: n.maxY - 14, width: n.width, align: .center, alpha: a * CGFloat(p))
    let th = textTop(ctx, f.title, copy.serif, 44, WINE, x: 96 - 24 * CGFloat(1 - p), top: 420, width: 610, alpha: a * CGFloat(p), lineSpacing: 1.05)
    textTop(ctx, f.line, copy.regular, 23, MUTED, x: 98, top: 420 - th - 18, width: 560, alpha: a * CGFloat(q), lineSpacing: 1.3)
    let rise = 60 * (1 - prog(t, 0.1, 0.9))
    let c = CGPoint(x: 960, y: 360 - CGFloat(rise) + CGFloat(5 * sin(t * 1.4)))
    let pa = a * CGFloat(prog(t, 0.1))
    switch f.screen {
    case .frames(let dir, let delay):
        phone(ctx, frame(dir, t - delay), center: c, h: 620, alpha: pa)
    case .pan(let from, let to):
        // Hold briefly, glide, hold: the move eases over the middle of the scene
        let k = easeInOut((t - 0.5) / max(0.1, f.dur - 1.1))
        let top = STOPS[from]! + (STOPS[to]! - STOPS[from]!) * k
        phonePage(ctx, pageImg, top: top, scale: pageValue("scale"), center: c, h: 620, alpha: pa)
    }
}

func drawOutro(_ ctx: CGContext, _ t: Double, _ a: CGFloat) {
    logo(ctx, CGPoint(x: 640, y: 560), 96, alpha: a * CGFloat(prog(t, 0.15, 0.43)), sweep: (t - 1.05) / 0.8)
    textTop(ctx, copy.outro1, copy.serif, 42, hex("#ffffff"), x: 60, top: 482, width: CGFloat(W) - 120, align: .center, alpha: a * CGFloat(prog(t, 0.3)))
    textTop(ctx, copy.outro2, copy.regular, 26, GOLD, x: 60, top: 414, width: CGFloat(W) - 120, align: .center, alpha: a * CGFloat(prog(t, 0.7)))
    textTop(ctx, LANGS_LINE, copy.regular, 20, hex("#aab2c5"), x: 60, top: 366, width: CGFloat(W) - 120, align: .center, alpha: a * CGFloat(prog(t, 1.0)))
    // URL in a gold-edged pill
    let pa = a * CGFloat(prog(t, 1.3))
    let b = CGRect(x: 640 - 240, y: 236, width: 480, height: 62)
    ctx.saveGState(); ctx.setAlpha(pa)
    ctx.addPath(roundRect(b, 31)); ctx.setFillColor(hex("#ffffff", 0.06)); ctx.fillPath()
    ctx.addPath(roundRect(b.insetBy(dx: 1, dy: 1), 30)); ctx.setLineWidth(2); ctx.replacePathWithStrokedPath(); ctx.clip()
    ctx.drawLinearGradient(goldG, start: CGPoint(x: b.minX, y: 0), end: CGPoint(x: b.maxX, y: 0), options: EXT)
    ctx.restoreGState()
    textTop(ctx, URL_LINE, "AvenirNext-DemiBold", 23, hex("#f6dc95"), x: b.minX, top: b.maxY - 14, width: b.width, align: .center, alpha: pa)
    textTop(ctx, COPYRIGHT, "AvenirNext-Medium", 15, hex("#8e96aa"), x: 0, top: 70, width: CGFloat(W), align: .center, alpha: a)
}

func render(_ ctx: CGContext, _ t: Double) {
    // Background: navy for the studio logo and the outro, cream for the invitation scenes (cross-faded)
    let creamW = min(clamp((t - INTRO + FADE) / (2 * FADE)), clamp((outroStart + FADE - t) / (2 * FADE)))
    if creamW < 1 { navyBackground(ctx, t) }
    if creamW > 0 {
        ctx.saveGState(); ctx.setAlpha(CGFloat(creamW)); ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        creamBackground(ctx, t)
        ctx.endTransparencyLayer(); ctx.restoreGState()
    }
    if t < INTRO { drawIntro(ctx, t, CGFloat(1 - smooth(2.2, 2.7, t))) }
    if t > INTRO - FADE && t < featStart + FADE { drawTitle(ctx, t - INTRO, sceneAlpha(t, INTRO, TITLE)) }
    for (i, f) in copy.features.enumerated() {
        let s = featStarts[i]
        if t > s - FADE && t < s + f.dur + FADE { drawFeature(ctx, t - s, sceneAlpha(t, s, f.dur), i) }
    }
    if t > outroStart - FADE { drawOutro(ctx, t - outroStart, CGFloat(clamp((t - outroStart + FADE) / FADE))) }
}

// --- Encode ---
let mp4 = URL(fileURLWithPath: "\(outDir)/invite-promo-\(lang).mp4")
try? FileManager.default.removeItem(at: mp4)
let writer = try! AVAssetWriter(outputURL: mp4, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 2_600_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel, AVVideoMaxKeyFrameIntervalKey: 60]
])
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H
])
writer.add(input)

// Soundtrack: 16-bit stereo 44.1 kHz WAV, encoded to AAC and interleaved with the video frames
let AUDIO_RATE = 44100
let audioPCM: [Int16] = {
    guard let i = args.firstIndex(of: "-audio"), i + 1 < args.count else { return [] }
    let d = try! Data(contentsOf: URL(fileURLWithPath: args[i + 1]))
    var o = 12
    while o + 8 <= d.count {
        let id = String(data: d[o..<o + 4], encoding: .ascii)
        let size = Int(d[o + 4..<o + 8].withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
        if id == "data" { return d[o + 8..<o + 8 + size].withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) } }
        o += 8 + size
    }
    fatalError("no data chunk in \(args[i + 1])")
}()
var asbd = AudioStreamBasicDescription(mSampleRate: Float64(AUDIO_RATE), mFormatID: kAudioFormatLinearPCM,
                                       mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
                                       mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 2, mBitsPerChannel: 16, mReserved: 0)
var audioFormat: CMAudioFormatDescription?
CMAudioFormatDescriptionCreate(allocator: nil, asbd: &asbd, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &audioFormat)
let audioInput: AVAssetWriterInput? = audioPCM.isEmpty ? nil : AVAssetWriterInput(mediaType: .audio, outputSettings: [
    AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: AUDIO_RATE, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 160_000
], sourceFormatHint: audioFormat)
if let a = audioInput { a.expectsMediaDataInRealTime = false; writer.add(a) }
var audioPos = 0, audioDone = false
let audioFrames = audioPCM.count / 2
/// Appends soundtrack frames up to `limit` while the audio input accepts them
func appendAudio(upTo limit: Int) {
    guard let a = audioInput else { return }
    while audioPos < min(limit, audioFrames) && a.isReadyForMoreMediaData {
        let n = min(4096, min(limit, audioFrames) - audioPos), bytes = n * 4
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: bytes, blockAllocator: nil, customBlockSource: nil,
                                           offsetToData: 0, dataLength: bytes, flags: 0, blockBufferOut: &block)
        audioPCM.withUnsafeBytes { raw in _ = CMBlockBufferReplaceDataBytes(with: raw.baseAddress! + audioPos * 4, blockBuffer: block!, offsetIntoDestination: 0, dataLength: bytes) }
        var sb: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: nil, dataBuffer: block!, formatDescription: audioFormat!, sampleCount: n,
                                                             presentationTimeStamp: CMTime(value: CMTimeValue(audioPos), timescale: CMTimeScale(AUDIO_RATE)),
                                                             packetDescriptions: nil, sampleBufferOut: &sb)
        a.append(sb!)
        audioPos += n
    }
    // The writer keeps waiting for more audio until the input is finished, which would stall the video input
    if audioPos >= audioFrames && !audioDone { a.markAsFinished(); audioDone = true }
}
writer.startWriting(); writer.startSession(atSourceTime: .zero)

// Optional "-frames t1,t2,…": write those moments as JPEGs next to the video instead of encoding (for checking)
let checkTimes: [Double] = {
    guard let i = args.firstIndex(of: "-frames"), i + 1 < args.count else { return [] }
    return args[i + 1].split(separator: ",").compactMap { Double($0) }
}()
if !checkTimes.isEmpty {
    for tt in checkTimes {
        let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
        render(ctx, tt)
        let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
        try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85])!.write(to: URL(fileURLWithPath: "\(outDir)/check-\(lang)-\(tt).jpg"))
    }
    print("total \(total) s; wrote \(checkTimes.count) check frames")
    exit(0)
}

let frames = Int(total * Double(FPS))
let posterFrame = Int((INTRO + TITLE * 0.8) * Double(FPS))
for i in 0..<frames {
    // Keep the audio about half a second ahead of the video so the writer can interleave them
    let audioLimit = Int(Double(i + 15) / Double(FPS) * Double(AUDIO_RATE))
    appendAudio(upTo: audioLimit)
    // A blocked video input means the writer wants audio first, so feed audio past the limit until video is accepted again
    while !input.isReadyForMoreMediaData {
        if writer.status == .failed { fatalError("writer failed: \(String(describing: writer.error))") }
        appendAudio(upTo: audioFrames); Thread.sleep(forTimeInterval: 0.002)
    }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    guard let buf = pb else { fatalError("no pixel buffer") }
    CVPixelBufferLockBaseAddress(buf, [])
    let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
    autoreleasepool { render(ctx, Double(i) / Double(FPS)) }
    if i == posterFrame, let img = ctx.makeImage() {
        let rep = NSBitmapImageRep(cgImage: img)
        try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85])!.write(to: URL(fileURLWithPath: "\(outDir)/invite-promo-\(lang).jpg"))
    }
    CVPixelBufferUnlockBaseAddress(buf, [])
    adaptor.append(buf, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: FPS))
}
input.markAsFinished()
while audioInput != nil && audioPos < audioFrames {
    if writer.status == .failed { fatalError("writer failed: \(String(describing: writer.error))") }
    appendAudio(upTo: audioFrames); Thread.sleep(forTimeInterval: 0.002)
}
if !audioDone { audioInput?.markAsFinished() }
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
print(writer.status == .completed ? "wrote \(mp4.path) (\(frames) frames, \(total) s)" : "failed: \(String(describing: writer.error))")

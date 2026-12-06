// Renders the promo video for the wedding party app (web app + its Unity runner game "Love Run").
// One 1280×720 H.264 MP4 with AAC audio (about 54 s) plus a poster JPEG per language.
//
// Inputs:
//   <shots>/<lang>-{home,home2,draw,wish,fort,photo,admin}.jpg  phone screenshots (tools/capture-app.swift; admin kept from the first capture)
//   <rec>/<lang>/<clip>/NNNN.jpg                           1280×720 gameplay frames at 30 fps (Jumpman: AutoRec, "-autorec")
//   <wav>                                                   soundtrack from tools/make-promo-music.swift (optional, "-audio <wav>")
// Usage: swift tools/make-promo.swift <en|ja|zh> tools/promo-shots <rec dir> assets/generated/video -audio <wav>
//
// Every screen uses sample couple names. The engagement clip starts after its stage banner has gone,
// because the banner shows the real couple's engagement date and place. The game's title screen draws the names with a subset font that
// lacks the sample names' glyphs, so a label with the sample names is painted over it (see `nameChip`).
import AppKit
import AVFoundation
import CoreText

let args = CommandLine.arguments
let lang = args.count > 1 ? args[1] : "en"
let shotDir = args.count > 2 ? args[2] : "tools/promo-shots"
let recDir = args.count > 3 ? args[3] : "rec"
let outDir = args.count > 4 ? args[4] : "assets/generated/video"

let W = 1280, H = 720, FPS: Int32 = 30
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

// --- Texts per language ---
struct Feature { let shot: String; let title: String; let line: String }
struct Clip { let dir: String; let start: Int; let dur: Double; let caption: String }
struct Copy {
    let title: String, tagline: String, features: [Feature]
    let gameEyebrow: String, gameLine: String, clips: [Clip]
    let outro1: String, outro2: String, couple: String
    let serif: String, bold: String, regular: String
}

let COPY: [String: Copy] = [
    "en": Copy(title: "Wedding Party Game Park", tagline: "A wedding where every guest plays",
               features: [
                   Feature(shot: "home2", title: "Scan a QR code. That's it.", line: "No app, no sign-up. A stamp rally leads guests through the whole party."),
                   Feature(shot: "draw", title: "A card draw of memories", line: "Every card is a moment from the couple's story. Only three rare cards in the hall, same odds for all."),
                   Feature(shot: "wish", title: "Live wishes", line: "Messages fly across every phone the moment they are sent."),
                   Feature(shot: "fort", title: "A letter and a lucky draw", line: "Open a letter from the couple, then draw a New Year's fortune."),
                   Feature(shot: "photo", title: "Photo prints by mail", line: "Each guest picks a photo. It is printed and mailed after the wedding."),
                   Feature(shot: "admin", title: "An admin console for the couple", line: "Guests online, prizes and data, all on one screen.")
               ],
               gameEyebrow: "A Unity 3D game inside the app", gameLine: "Run with the couple from Hong Kong to the wedding hall",
               clips: [
                   Clip(dir: "01_title", start: 0, dur: 2.4, caption: "Plays right in the browser. Nothing to install."),
                   Clip(dir: "02_hongkong", start: 30, dur: 3.0, caption: "Tap to jump, hold to jump higher, swipe down to slide"),
                   Clip(dir: "03_taipei", start: 0, dur: 2.6, caption: "Seven stages: Hong Kong, Taipei, Nagoya, Kinmen…"),
                   Clip(dir: "04_proposal", start: 120, dur: 3.4, caption: "The couple's own story along the way: the proposal"),
                   Clip(dir: "06_engagement", start: 162, dur: 2.6, caption: "…the engagement tea ceremony"),
                   Clip(dir: "07_finale", start: 90, dur: 4.06, caption: "…and the wedding. Live leaderboard: the top three go on stage")
               ],
               outro1: "Make your special day unforgettable.", outro2: "Custom apps and games by Helios Studio",
               couple: "Daniel & Emily", serif: "Baskerville-SemiBold", bold: "AvenirNext-Bold", regular: "AvenirNext-Medium"),
    "ja": Copy(title: "結婚式パーティーゲーム", tagline: "ゲスト全員が遊べる結婚式",
               features: [
                   Feature(shot: "home2", title: "QR コードを読み取るだけ", line: "アプリもアカウント登録も不要。スタンプラリーでパーティーをめぐります。"),
                   Feature(shot: "draw", title: "思い出のカードガチャ", line: "どのカードもふたりの思い出のひとコマ。レアカードは会場で 3 枚だけ、確率は全員同じ。"),
                   Feature(shot: "wish", title: "リアルタイムのメッセージ", line: "送ったお祝いが、その瞬間に全員のスマホを流れます。"),
                   Feature(shot: "fort", title: "ないしょの手紙と開運みくじ", line: "ふたりからの手紙を開けて、元旦の開運みくじを引こう。"),
                   Feature(shot: "photo", title: "写真をプリントして郵送", line: "ゲストが選んだ 1 枚を、式のあとにプリントしてお届けします。"),
                   Feature(shot: "admin", title: "新郎新婦のための管理画面", line: "オンラインのゲスト、景品、データをひとつの画面で。")
               ],
               gameEyebrow: "アプリの中の Unity 3D ゲーム", gameLine: "ふたりといっしょに、香港から結婚式場まで駆け抜けよう",
               clips: [
                   Clip(dir: "01_title", start: 0, dur: 2.4, caption: "ブラウザですぐ遊べる。インストール不要"),
                   Clip(dir: "02_hongkong", start: 30, dur: 3.0, caption: "タップでジャンプ、長押しで高く、下スワイプでスライディング"),
                   Clip(dir: "03_taipei", start: 0, dur: 2.6, caption: "香港、台北、名古屋、金門……全 7 ステージ"),
                   Clip(dir: "04_proposal", start: 120, dur: 3.4, caption: "道中にはふたりの物語。プロポーズ"),
                   Clip(dir: "06_engagement", start: 162, dur: 2.6, caption: "結納（文定）の甘いお茶"),
                   Clip(dir: "07_finale", start: 90, dur: 4.06, caption: "そして結婚式へ。ランキング上位 3 名はステージで表彰")
               ],
               outro1: "特別な一日を、忘れられない思い出に。", outro2: "オーダーメイドのアプリとゲームは Helios Studio へ",
               couple: "健太 & 美咲", serif: "HiraMinProN-W6", bold: "HiraginoSans-W7", regular: "HiraginoSans-W5"),
    "zh": Copy(title: "婚禮派對遊樂園", tagline: "每位賓客都能一起玩的婚禮",
               features: [
                   Feature(shot: "home2", title: "掃 QR Code 就能玩", line: "不用安裝、不用註冊，集章活動帶著賓客玩遍整場派對。"),
                   Feature(shot: "draw", title: "回憶抽抽卡", line: "每張卡都是新人的一段回憶。全場只有三張稀有卡，每位賓客機率相同。"),
                   Feature(shot: "wish", title: "即時祝福彈幕", line: "送出的祝福，在同一瞬間飛過每個人的手機。"),
                   Feature(shot: "fort", title: "悄悄話與開運籤", line: "拆開新人寫給你的信，再抽一支元旦開運籤。"),
                   Feature(shot: "photo", title: "照片沖印寄到府", line: "賓客選好的一張照片，婚禮後沖印並郵寄。"),
                   Feature(shot: "admin", title: "新人專用管理畫面", line: "在線賓客、獎品與資料，一個畫面全部掌握。")
               ],
               gameEyebrow: "App 裡的 Unity 3D 遊戲", gameLine: "陪新人從香港一路跑到婚禮會場",
               clips: [
                   Clip(dir: "01_title", start: 0, dur: 2.4, caption: "打開網頁就能玩，不用安裝"),
                   Clip(dir: "02_hongkong", start: 30, dur: 3.0, caption: "點一下跳、長按跳更高，往下滑就滑行"),
                   Clip(dir: "03_taipei", start: 0, dur: 2.6, caption: "香港、台北、名古屋、金門……共七關"),
                   Clip(dir: "04_proposal", start: 120, dur: 3.4, caption: "沿途重現兩人的愛情故事：求婚"),
                   Clip(dir: "06_engagement", start: 162, dur: 2.6, caption: "文定奉甜茶"),
                   Clip(dir: "07_finale", start: 90, dur: 4.06, caption: "最後抵達婚禮會場！排行榜即時更新，前三名上台領獎")
               ],
               outro1: "讓你的大日子，成為難忘的回憶。", outro2: "客製化 App 與遊戲，就找 Helios Studio",
               couple: "家豪 & 雅婷", serif: "STSongti-TC-Bold", bold: "PingFangTC-Semibold", regular: "PingFangTC-Medium")
]
let copy = COPY[lang] ?? COPY["en"]!
let LANGS_LINE = "English · 日本語 · 繁體中文"
let URL_LINE = "helios3381.github.io/Helios-Studio"
let COPYRIGHT = "© 2026 Helios Studios All rights reserved."
let GAME_TITLE = "LOVE RUN"

// --- Colours: the studio's navy and gold, and the wedding app's wine and cream ---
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

// --- Gameplay frames ---
func clipFrame(_ c: Clip, _ t: Double) -> CGImage? {
    let dir = "\(recDir)/\(lang)/\(c.dir)"
    let count = (try? FileManager.default.contentsOfDirectory(atPath: dir).filter { $0.hasSuffix(".jpg") }.count) ?? 0
    guard count > 0 else { fatalError("missing gameplay frames in \(dir)") }
    let i = min(count - 1, c.start + Int(t * Double(FPS)))
    return loadImage(String(format: "%@/%04d.jpg", dir, i))
}

/// Sample names over the game's title chip (chip rect measured on the 1280×720 frame, origin top-left)
func nameChip(_ ctx: CGContext, frame: CGRect, scale: CGFloat) {
    let chip = CGRect(x: 368, y: 289, width: 544, height: 49)
    let r = CGRect(x: frame.minX + chip.minX * scale, y: frame.maxY - chip.maxY * scale, width: chip.width * scale, height: chip.height * scale)
    ctx.addPath(roundRect(r, r.height / 2)); ctx.setFillColor(hex("#fdf8f2")); ctx.fillPath()
    let size = r.height * 0.46
    let f = font(copy.regular, size)
    let lineH = CTFontGetAscent(f) + CTFontGetDescent(f) + 4
    textTop(ctx, "\(copy.couple)   ·   2027.01.01", copy.regular, size, hex("#7a2236"), x: r.minX, top: r.midY + lineH / 2 + 1, width: r.width, align: .center)
}

// --- Timeline ---
let INTRO = 2.7, TITLE = 4.2, FEAT = 3.6, CHAPTER = 2.6, OUTRO = 5.0, FADE = 0.45
let featStart = INTRO + TITLE
let chapterStart = featStart + Double(copy.features.count) * FEAT
let clipsStart = chapterStart + CHAPTER
let clipsTotal = copy.clips.reduce(0) { $0 + $1.dur }
let outroStart = clipsStart + clipsTotal
let total = outroStart + OUTRO

var shots: [String: CGImage] = [:]
for f in copy.features + [Feature(shot: "home", title: "", line: "")] {
    guard let img = loadImage("\(shotDir)/\(lang)-\(f.shot).jpg") else { fatalError("missing screenshot \(lang)-\(f.shot).jpg") }
    shots[f.shot] = img
}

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
    phone(ctx, shots["home"]!, center: CGPoint(x: 960, y: 360 - 70 * CGFloat(1 - prog(t, 0.2, 0.9)) + CGFloat(float)), h: 620, alpha: a * CGFloat(prog(t, 0.2)))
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
    phone(ctx, shots[f.shot]!, center: CGPoint(x: 960, y: 360 - CGFloat(rise) + CGFloat(5 * sin(t * 1.4))), h: 620, alpha: a * CGFloat(prog(t, 0.1)))
}

func drawChapter(_ ctx: CGContext, _ t: Double, _ a: CGFloat) {
    textTop(ctx, copy.gameEyebrow, copy.bold, 22, GOLD, x: 0, top: 470, width: CGFloat(W), align: .center, alpha: a * CGFloat(prog(t, 0.1)))
    let p = prog(t, 0.3, 0.8)
    goldLine(ctx, GAME_TITLE, "AvenirNext-Heavy", 104 + 8 * CGFloat(1 - p), cx: 640, y: 318, alpha: a * CGFloat(p), tracking: 10)
    textTop(ctx, copy.gameLine, copy.regular, 26, hex("#e6e9f2"), x: 0, top: 268, width: CGFloat(W), align: .center, alpha: a * CGFloat(prog(t, 0.8)))
}

/// Full-screen gameplay with a slow push-in and a caption in the lower third
func drawClip(_ ctx: CGContext, _ t: Double, _ a: CGFloat, _ c: Clip, first: Bool) {
    guard a > 0.001, let img = clipFrame(c, t) else { return }
    let z = 1 + 0.035 * CGFloat(t / c.dur)
    let fw = CGFloat(W) * z, fh = CGFloat(H) * z
    let frame = CGRect(x: (CGFloat(W) - fw) / 2, y: (CGFloat(H) - fh) / 2, width: fw, height: fh)
    ctx.saveGState(); ctx.setAlpha(a)
    ctx.interpolationQuality = .high
    ctx.draw(img, in: frame)
    if c.dir == "01_title" { nameChip(ctx, frame: frame, scale: z) }
    // Lower-third shade and caption
    let shade = grad([(0, "#0a0e18", 0.9), (0.45, "#0a0e18", 0.62), (1, "#0a0e18", 0)])
    ctx.drawLinearGradient(shade, start: .zero, end: CGPoint(x: 0, y: 240), options: [])
    ctx.restoreGState()
    let cp = prog(t, 0.2, 0.5)
    ctx.saveGState(); ctx.setAlpha(a * CGFloat(cp))
    ctx.addRect(CGRect(x: 72, y: 66, width: 5, height: 46)); ctx.clip()
    ctx.drawLinearGradient(goldG, start: CGPoint(x: 0, y: 112), end: CGPoint(x: 0, y: 66), options: EXT)
    ctx.restoreGState()
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -2), blur: 8, color: hex("#000000", 0.6))
    textTop(ctx, c.caption, copy.bold, 30, hex("#ffffff"), x: 94 - 16 * CGFloat(1 - cp), top: 112, width: 1100, alpha: a * CGFloat(cp))
    ctx.restoreGState()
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
    // Background: navy for the studio and the game chapter, cream for the app scenes (cross-faded)
    let creamW = min(clamp((t - INTRO + FADE) / (2 * FADE)), clamp((chapterStart + FADE - t) / (2 * FADE)))
    if creamW < 1 { navyBackground(ctx, t) }
    if creamW > 0 {
        ctx.saveGState(); ctx.setAlpha(CGFloat(creamW)); ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        creamBackground(ctx, t)
        ctx.endTransparencyLayer(); ctx.restoreGState()
    }
    if t < INTRO { drawIntro(ctx, t, CGFloat(1 - smooth(2.2, 2.7, t))) }
    if t > INTRO - FADE && t < featStart + FADE { drawTitle(ctx, t - INTRO, sceneAlpha(t, INTRO, TITLE)) }
    for i in 0..<copy.features.count {
        let s = featStart + Double(i) * FEAT
        if t > s - FADE && t < s + FEAT + FADE { drawFeature(ctx, t - s, sceneAlpha(t, s, FEAT), i) }
    }
    if t > chapterStart - FADE && t < clipsStart + FADE { drawChapter(ctx, t - chapterStart, sceneAlpha(t, chapterStart, CHAPTER)) }
    var s = clipsStart
    for (i, c) in copy.clips.enumerated() {
        // Clips cut into each other with a short cross-fade; the first fades in from the chapter card, the last out to the outro
        let fadeIn = i == 0 ? sceneAlpha(t, s, c.dur + 10) : CGFloat(1)
        let fadeOut = i == copy.clips.count - 1 ? CGFloat(clamp((s + c.dur - t) / FADE)) : 1
        if t >= s - (i == 0 ? FADE : 0) && t < s + c.dur + (i == copy.clips.count - 1 ? 0 : 0.25) {
            let local = max(0, t - s)
            var a = min(fadeIn, fadeOut)
            if i > 0 && t < s + 0.25 { a = CGFloat(clamp((t - s) / 0.25)) }
            drawClip(ctx, local, a, c, first: i == 0)
        }
        s += c.dur
    }
    if t > outroStart - FADE { drawOutro(ctx, t - outroStart, CGFloat(clamp((t - outroStart + FADE) / FADE))) }
}

// --- Encode ---
let mp4 = URL(fileURLWithPath: "\(outDir)/wedding-promo-\(lang).mp4")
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
        try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.85])!.write(to: URL(fileURLWithPath: "\(outDir)/wedding-promo-\(lang).jpg"))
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

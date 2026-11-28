// Renders the promo video for the wedding party app (web + Unity) from the screenshots in tools/promo-shots.
// One 1280×720 H.264 MP4 (about 34 s, no audio) plus a poster JPEG per language.
// Usage: swift tools/make-promo.swift <en|ja|zh> tools/promo-shots assets/generated/video
// The screenshots use sample couple names; the Unity title screen still has the real names baked in,
// so a label with the sample names is painted over it (see `nameLabel`).
import AppKit
import AVFoundation
import CoreText

let args = CommandLine.arguments
let lang = args.count > 1 ? args[1] : "en"
let shotDir = args.count > 2 ? args[2] : "tools/promo-shots"
let outDir = args.count > 3 ? args[3] : "assets/generated/video"

let W = 1280, H = 720, FPS: Int32 = 30
let cs = CGColorSpace(name: CGColorSpace.sRGB)!

// --- Texts per language ---
struct Feature { let shot: String; let title: String; let line: String }
struct Copy {
    let presents: String, title: String, tagline: String, features: [Feature]
    let outro1: String, outro2: String, couple: String, bold: String, regular: String
}

let COPY: [String: Copy] = [
    "en": Copy(presents: "presents", title: "Wedding Party Game Park", tagline: "A wedding where every guest plays",
               features: [
                   Feature(shot: "home", title: "Scan a QR code. That's it.", line: "No app, no sign-up. A stamp rally guides guests through the party."),
                   Feature(shot: "game", title: "A Unity runner game", line: "Play on any phone with a live leaderboard. The top three go on stage."),
                   Feature(shot: "draw", title: "A fair prize card draw", line: "Only three rare cards for the whole hall, with equal odds for everyone."),
                   Feature(shot: "wish", title: "Live wishes", line: "Messages fly across every phone the moment they are sent."),
                   Feature(shot: "photo", title: "Photo prints by mail", line: "Guests pick a photo. It is printed and mailed after the wedding."),
                   Feature(shot: "admin", title: "An admin console for the couple", line: "See who is online, manage prizes and fix data, all in one place.")
               ],
               outro1: "Make your special day unforgettable.", outro2: "Custom apps by Helios Studio",
               couple: "Daniel & Emily", bold: "AvenirNext-Heavy", regular: "AvenirNext-DemiBold"),
    "ja": Copy(presents: "提供", title: "結婚式パーティーゲーム", tagline: "ゲスト全員が遊べる結婚式",
               features: [
                   Feature(shot: "home", title: "QR コードを読み取るだけ", line: "アプリもアカウント登録も不要。スタンプラリーでパーティーを楽しめます。"),
                   Feature(shot: "game", title: "Unity のランゲーム", line: "スマホでそのまま遊べて、ランキングはリアルタイム。上位 3 名はステージで表彰。"),
                   Feature(shot: "draw", title: "公平な景品カードガチャ", line: "レアカードは会場全体で 3 枚だけ。全員が同じ確率です。"),
                   Feature(shot: "wish", title: "リアルタイムのメッセージ", line: "送ったメッセージが、その瞬間に全員のスマホを流れます。"),
                   Feature(shot: "photo", title: "写真をプリントして郵送", line: "ゲストが選んだ写真を、式のあとにプリントしてお届けします。"),
                   Feature(shot: "admin", title: "新郎新婦のための管理画面", line: "オンラインのゲスト、景品、データをひとつの画面で管理。")
               ],
               outro1: "特別な一日を、忘れられない思い出に。", outro2: "オーダーメイドのアプリは Helios Studio へ",
               couple: "健太 & 美咲", bold: "HiraginoSans-W7", regular: "HiraginoSans-W5"),
    "zh": Copy(presents: "榮譽出品", title: "婚禮派對遊樂園", tagline: "每位賓客都能一起玩的婚禮",
               features: [
                   Feature(shot: "home", title: "掃 QR Code 就能玩", line: "不用安裝、不用註冊，集章活動帶著賓客玩遍整場派對。"),
                   Feature(shot: "game", title: "Unity 跑酷遊戲", line: "用手機直接玩，排行榜即時更新，前三名上台領獎。"),
                   Feature(shot: "draw", title: "公平的獎品抽卡", line: "全場只有三張稀有卡，每位賓客機率相同。"),
                   Feature(shot: "wish", title: "即時祝福彈幕", line: "送出的祝福，在同一瞬間飛過每個人的手機。"),
                   Feature(shot: "photo", title: "照片沖印寄到府", line: "賓客選好的照片，婚禮後沖印並郵寄。"),
                   Feature(shot: "admin", title: "新人專用管理畫面", line: "在線賓客、獎品與資料，一個畫面全部掌握。")
               ],
               outro1: "讓你的大日子，成為難忘的回憶。", outro2: "客製化 App，就找 Helios Studio",
               couple: "家豪 & 雅婷", bold: "PingFangTC-Semibold", regular: "PingFangTC-Medium")
]
let copy = COPY[lang] ?? COPY["en"]!
let LANGS_LINE = "English · 日本語 · 繁體中文"
let URL_LINE = "helios3381.github.io/Helios-Studio"
let COPYRIGHT = "© 2026 Helios Studios All rights reserved."

// --- Colours (studio site palette + the wedding app's wine red) ---
func hex(_ s: String, _ a: CGFloat = 1) -> CGColor {
    var v: UInt64 = 0
    Scanner(string: String(s.dropFirst())).scanHexInt64(&v)
    return CGColor(colorSpace: cs, components: [CGFloat((v >> 16) & 255) / 255, CGFloat((v >> 8) & 255) / 255, CGFloat(v & 255) / 255, a])!
}
let INK = hex("#1c2333"), MUTED = hex("#5d6577"), SUN = hex("#f59e0b"), SUN2 = hex("#ea580c"), WINE = hex("#8f1738")

// --- Helpers ---
func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func ease(_ x: Double) -> Double { let t = clamp(x); return 1 - pow(1 - t, 3) }
/// 0→1 over [a, a+d] with ease-out, used for fade/slide-ins
func prog(_ t: Double, _ a: Double, _ d: Double = 0.6) -> Double { ease((t - a) / d) }

func loadImage(_ name: String) -> CGImage {
    let url = URL(fileURLWithPath: "\(shotDir)/\(name).jpg")
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("missing screenshot \(url.path)")
    }
    return img
}

/// Draws text inside a rect (CG coordinates, origin bottom-left), wrapping lines
func text(_ ctx: CGContext, _ s: String, _ font: String, _ size: CGFloat, _ color: CGColor, _ rect: CGRect, align: CTTextAlignment = .left, alpha: CGFloat = 1) {
    guard alpha > 0.001 else { return }
    let f = CTFontCreateWithName(font as CFString, size, nil)
    var al = align
    let ps = withUnsafeBytes(of: &al) { p -> CTParagraphStyle in
        var setting = CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: p.baseAddress!)
        return CTParagraphStyleCreate(&setting, 1)
    }
    let attr = NSAttributedString(string: s, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): f,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTParagraphStyleAttributeName as String): ps
    ])
    let fs = CTFramesetterCreateWithAttributedString(attr)
    let frame = CTFramesetterCreateFrame(fs, CFRange(location: 0, length: 0), CGPath(rect: rect, transform: nil), nil)
    ctx.saveGState(); ctx.setAlpha(alpha); ctx.textMatrix = .identity
    CTFrameDraw(frame, ctx)
    ctx.restoreGState()
}

/// Draws text with its top edge at `top` (CG coordinates) and returns the height it used, so lines can stack
@discardableResult
func textTop(_ ctx: CGContext, _ s: String, _ font: String, _ size: CGFloat, _ color: CGColor, x: CGFloat, top: CGFloat, width: CGFloat, align: CTTextAlignment = .left, alpha: CGFloat = 1) -> CGFloat {
    let f = CTFontCreateWithName(font as CFString, size, nil)
    let fs = CTFramesetterCreateWithAttributedString(NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): f]))
    let h = ceil(CTFramesetterSuggestFrameSizeWithConstraints(fs, CFRange(location: 0, length: 0), nil, CGSize(width: width, height: .greatestFiniteMagnitude), nil).height) + 4
    text(ctx, s, font, size, color, CGRect(x: x, y: top - h, width: width, height: h), align: align, alpha: alpha)
    return h
}

func roundRect(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }

/// Sun mark (same design as the site logo)
func sun(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat, _ color: CGColor, rot: CGFloat = 0) {
    ctx.saveGState()
    ctx.setFillColor(color); ctx.fillEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    ctx.setStrokeColor(color); ctx.setLineWidth(r * 0.41); ctx.setLineCap(.round)
    for i in 0..<8 {
        let a = CGFloat(i) * .pi / 4 + rot
        ctx.move(to: CGPoint(x: c.x + cos(a) * r * 1.65, y: c.y + sin(a) * r * 1.65))
        ctx.addLine(to: CGPoint(x: c.x + cos(a) * r * 2.2, y: c.y + sin(a) * r * 2.2))
    }
    ctx.strokePath(); ctx.restoreGState()
}

func background(_ ctx: CGContext, _ t: Double) {
    let g = CGGradient(colorsSpace: cs, colors: [hex("#fbf6ee"), hex("#f8e6e4")] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: CGFloat(H)), end: CGPoint(x: CGFloat(W), y: 0), options: [])
    // Slowly drifting warm glow
    let gx = 980 + 40 * sin(t * 0.4), gy = 420 + 30 * cos(t * 0.3)
    let glow = CGGradient(colorsSpace: cs, colors: [hex("#f59e0b", 0.22), hex("#f59e0b", 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: CGPoint(x: gx, y: gy), startRadius: 0, endCenter: CGPoint(x: gx, y: gy), endRadius: 460, options: [])
}

/// Phone mockup with a screenshot; `center` is the phone centre, `h` its height
func phone(_ ctx: CGContext, _ img: CGImage, center: CGPoint, h: CGFloat, alpha: CGFloat) {
    guard alpha > 0.001 else { return }
    let w = h * 0.5
    let r = CGRect(x: center.x - w / 2, y: center.y - h / 2, width: w, height: h)
    ctx.saveGState(); ctx.setAlpha(alpha)
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 34, color: hex("#3c280a", 0.35))
    ctx.addPath(roundRect(r, w * 0.14)); ctx.setFillColor(INK); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    let pad = w * 0.035
    let screen = r.insetBy(dx: pad, dy: pad)
    ctx.addPath(roundRect(screen, w * 0.11)); ctx.clip()
    // Fill the screen by width, anchored to the top of the screenshot
    let ih = screen.width * CGFloat(img.height) / CGFloat(img.width)
    ctx.draw(img, in: CGRect(x: screen.minX, y: screen.maxY - ih, width: screen.width, height: ih))
    ctx.restoreGState()
}

/// Paints sample names over the real names on the Unity title screen (rect in screenshot pixels, origin top-left)
func nameLabel(_ ctx: CGContext, frame: CGRect, imgSize: CGSize) {
    let sx = frame.width / imgSize.width, sy = frame.height / imgSize.height
    let label = CGRect(x: 256, y: 145, width: 288, height: 32)
    let r = CGRect(x: frame.minX + label.minX * sx, y: frame.maxY - (label.maxY * sy), width: label.width * sx, height: label.height * sy)
    ctx.addPath(roundRect(r, r.height / 2)); ctx.setFillColor(hex("#fffaf3")); ctx.fillPath()
    let size = r.height * 0.5
    let label2 = "\(copy.couple)  ·  2027.01.01"
    let f = CTFontCreateWithName(copy.regular as CFString, size, nil)
    let lineH = CTFontGetAscent(f) + CTFontGetDescent(f) + 4
    textTop(ctx, label2, copy.regular, size, hex("#6b2a2a"), x: r.minX, top: r.midY + lineH / 2 + 2, width: r.width, align: .center)
}

/// Landscape device frame for the Unity game screenshot
func tablet(_ ctx: CGContext, _ img: CGImage, center: CGPoint, w: CGFloat, alpha: CGFloat) {
    guard alpha > 0.001 else { return }
    let ih = w * CGFloat(img.height) / CGFloat(img.width)
    let pad: CGFloat = 14
    let outer = CGRect(x: center.x - w / 2 - pad, y: center.y - ih / 2 - pad, width: w + 2 * pad, height: ih + 2 * pad)
    ctx.saveGState(); ctx.setAlpha(alpha)
    ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 34, color: hex("#3c280a", 0.35))
    ctx.addPath(roundRect(outer, 30)); ctx.setFillColor(INK); ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    let screen = CGRect(x: center.x - w / 2, y: center.y - ih / 2, width: w, height: ih)
    ctx.saveGState(); ctx.addPath(roundRect(screen, 18)); ctx.clip()
    ctx.draw(img, in: screen)
    nameLabel(ctx, frame: screen, imgSize: CGSize(width: img.width, height: img.height))
    ctx.restoreGState(); ctx.restoreGState()
}

// --- Timeline ---
let INTRO = 3.0, TITLE = 3.5, FEAT = 4.2, OUTRO = 4.5, FADE = 0.45
let total = INTRO + TITLE + Double(copy.features.count) * FEAT + OUTRO
let shots: [String: CGImage] = Dictionary(uniqueKeysWithValues: (["home", "draw", "wish", "photo", "admin"].map { ($0, loadImage("\(lang)-\($0)")) }) + [("game", loadImage("game"))])

func sceneAlpha(_ t: Double, _ start: Double, _ dur: Double) -> CGFloat {
    CGFloat(min(clamp((t - start) / FADE), clamp((start + dur - t) / FADE)))
}

func drawIntro(_ ctx: CGContext, _ t: Double, _ a: CGFloat) {
    let p = prog(t, 0.1, 0.9)
    sun(ctx, CGPoint(x: 640, y: 450), 34 + 6 * CGFloat(p), SUN, rot: CGFloat(t * 0.4))
    textTop(ctx, "Helios Studio", "AvenirNext-Heavy", 56, INK, x: 0, top: 340, width: CGFloat(W), align: .center, alpha: a * CGFloat(prog(t, 0.6)))
    textTop(ctx, copy.presents, copy.regular, 24, MUTED, x: 0, top: 262, width: CGFloat(W), align: .center, alpha: a * CGFloat(prog(t, 1.2)))
}

func drawTitle(_ ctx: CGContext, _ t: Double, _ a: CGFloat) {
    let p = prog(t, 0.1), q = prog(t, 0.5)
    let th = textTop(ctx, copy.title, copy.bold, 60, WINE, x: 90 - 30 * CGFloat(1 - p), top: 500, width: 660, alpha: a * CGFloat(p))
    let gh = textTop(ctx, copy.tagline, copy.regular, 28, INK, x: 92, top: 500 - th - 18, width: 640, alpha: a * CGFloat(q))
    ctx.saveGState(); ctx.setAlpha(a * CGFloat(q)); ctx.setFillColor(SUN)
    ctx.fill(CGRect(x: 92, y: 500 - th - 18 - gh - 22, width: 90 * q, height: 5)); ctx.restoreGState()
    phone(ctx, shots["home"]!, center: CGPoint(x: 960, y: 360 - 60 * (1 - prog(t, 0.2, 0.8))), h: 600, alpha: a * CGFloat(prog(t, 0.2)))
}

func drawFeature(_ ctx: CGContext, _ t: Double, _ a: CGFloat, _ i: Int) {
    let f = copy.features[i]
    let p = prog(t, 0.15), q = prog(t, 0.45)
    // Step number
    let n = CGRect(x: 92, y: 470, width: 56, height: 56)
    ctx.saveGState(); ctx.setAlpha(a * CGFloat(p)); ctx.addPath(roundRect(n, 16)); ctx.setFillColor(SUN); ctx.fillPath(); ctx.restoreGState()
    text(ctx, "\(i + 1)", "AvenirNext-Heavy", 30, hex("#1c1300"), CGRect(x: n.minX, y: n.minY + 8, width: n.width, height: 42), align: .center, alpha: a * CGFloat(p))
    let wide = f.shot == "game"
    let colW: CGFloat = wide ? 480 : 600
    let th = textTop(ctx, f.title, copy.bold, wide ? 40 : 46, INK, x: 92 - 24 * CGFloat(1 - p), top: 448, width: colW, alpha: a * CGFloat(p))
    textTop(ctx, f.line, copy.regular, 24, MUTED, x: 94, top: 448 - th - 16, width: colW - 20, alpha: a * CGFloat(q))
    let rise = 50 * (1 - prog(t, 0.1, 0.8))
    if wide {
        tablet(ctx, shots["game"]!, center: CGPoint(x: 900, y: 360 - rise), w: 640, alpha: a * CGFloat(prog(t, 0.1)))
    } else {
        phone(ctx, shots[f.shot]!, center: CGPoint(x: 960, y: 360 - rise), h: 600, alpha: a * CGFloat(prog(t, 0.1)))
    }
}

func drawOutro(_ ctx: CGContext, _ t: Double, _ a: CGFloat) {
    sun(ctx, CGPoint(x: 640, y: 560), 26, SUN, rot: CGFloat(t * 0.4))
    text(ctx, copy.outro1, copy.bold, 44, WINE, CGRect(x: 80, y: 420, width: W - 160, height: 70), align: .center, alpha: a * CGFloat(prog(t, 0.2)))
    text(ctx, copy.outro2, copy.regular, 28, INK, CGRect(x: 80, y: 365, width: W - 160, height: 50), align: .center, alpha: a * CGFloat(prog(t, 0.6)))
    text(ctx, LANGS_LINE, copy.regular, 22, SUN2, CGRect(x: 80, y: 315, width: W - 160, height: 40), align: .center, alpha: a * CGFloat(prog(t, 0.9)))
    // URL button
    let b = CGRect(x: 640 - 230, y: 220, width: 460, height: 64)
    ctx.saveGState(); ctx.setAlpha(a * CGFloat(prog(t, 1.2))); ctx.addPath(roundRect(b, 32)); ctx.setFillColor(INK); ctx.fillPath(); ctx.restoreGState()
    text(ctx, URL_LINE, "AvenirNext-DemiBold", 24, hex("#ffffff"), CGRect(x: b.minX, y: b.minY + 14, width: b.width, height: 36), align: .center, alpha: a * CGFloat(prog(t, 1.2)))
    text(ctx, COPYRIGHT, "AvenirNext-Medium", 16, MUTED, CGRect(x: 0, y: 40, width: W, height: 30), align: .center, alpha: a)
}

func render(_ ctx: CGContext, _ t: Double) {
    background(ctx, t)
    var s = 0.0
    if t < INTRO + FADE { drawIntro(ctx, t - s, sceneAlpha(t, s, INTRO) + (t < FADE ? 1 - CGFloat(t / FADE) : 0)) }
    s += INTRO
    if t > s - FADE && t < s + TITLE + FADE { drawTitle(ctx, t - s, sceneAlpha(t, s, TITLE)) }
    s += TITLE
    for i in 0..<copy.features.count {
        if t > s - FADE && t < s + FEAT + FADE { drawFeature(ctx, t - s, sceneAlpha(t, s, FEAT), i) }
        s += FEAT
    }
    if t > s - FADE { drawOutro(ctx, t - s, CGFloat(clamp((t - s) / FADE))) }
}

// --- Encode ---
let mp4 = URL(fileURLWithPath: "\(outDir)/wedding-promo-\(lang).mp4")
try? FileManager.default.removeItem(at: mp4)
let writer = try! AVAssetWriter(outputURL: mp4, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 1_400_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel, AVVideoMaxKeyFrameIntervalKey: 60]
])
input.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H
])
writer.add(input)
writer.startWriting(); writer.startSession(atSourceTime: .zero)

let frames = Int(total * Double(FPS))
let posterFrame = Int((INTRO + TITLE * 0.8) * Double(FPS))
for i in 0..<frames {
    while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
    var pb: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &pb)
    guard let buf = pb else { fatalError("no pixel buffer") }
    CVPixelBufferLockBaseAddress(buf, [])
    let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buf), width: W, height: H, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buf), space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
    render(ctx, Double(i) / Double(FPS))
    if i == posterFrame, let img = ctx.makeImage() {
        let rep = NSBitmapImageRep(cgImage: img)
        try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.82])!.write(to: URL(fileURLWithPath: "\(outDir)/wedding-promo-\(lang).jpg"))
    }
    CVPixelBufferUnlockBaseAddress(buf, [])
    adaptor.append(buf, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: FPS))
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()
print(writer.status == .completed ? "wrote \(mp4.path) (\(frames) frames, \(total) s)" : "failed: \(String(describing: writer.error))")

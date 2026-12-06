// Captures the wedding invitation site for its promo video (tools/make-invite-promo.swift), using headless Google Chrome
// through the DevTools protocol (390×844 viewport at 2×, iPhone user agent).
// It runs on the demo copy from tools/make-invite-demo.py (sample names and photos), never on the real invitation.
//
// Output in <out>/<lang>/:
//   title.jpg            the closed envelope
//   envelope/NNNN.jpg    the envelope opening at 30 fps. The page's timers and CSS animations are driven by a virtual clock
//                        (each animation is paused and set to its exact time), so frames are evenly spaced however slow capture is
//   gallery/NNNN.jpg     the photo carousel sliding through all photos at 30 fps
//   page.jpg, page.json  the whole opened page as one tall image (viewport screenshots stitched by scroll offset),
//                        with the RSVP form filled in, and the top of each section in CSS pixels
// Usage: swift tools/capture-invite.swift <en|ja|zh> http://127.0.0.1:<port>/ <out dir>
import AppKit

let args = CommandLine.arguments
let lang = args[1], base = args[2], outDir = "\(args[3])/\(lang)"
let pageLang = ["zh": "zh-TW", "ja": "ja", "en": "en"][lang]!
let port = 9334
let VW = 390, VH = 844, SCALE = 2, FPS = 30.0
let ENVELOPE_SECONDS = 5.0, GALLERY_SECONDS = 3.4

// Sample RSVP answers shown in the video
let RSVP: [String: (name: String, contact: String, msg: String)] = [
    "zh": ("小美", "0912-345-678", "恭喜你們！百年好合、永浴愛河 💕"),
    "ja": ("美優", "090-1234-5678", "ご結婚おめでとうございます！末永くお幸せに 💕"),
    "en": ("Amy", "amy@example.com", "Congratulations! Wishing you a lifetime of love 💕")
]

for d in ["", "/envelope", "/gallery"] {
    try? FileManager.default.removeItem(atPath: outDir + d)
    try! FileManager.default.createDirectory(atPath: outDir + d, withIntermediateDirectories: true)
}

// --- Chrome ---
let profile = NSTemporaryDirectory() + "invite-chrome-\(lang)"
try? FileManager.default.removeItem(atPath: profile)
let chrome = Process()
chrome.executableURL = URL(fileURLWithPath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
chrome.arguments = ["--headless=new", "--remote-debugging-port=\(port)", "--user-data-dir=\(profile)", "--no-first-run",
                    "--hide-scrollbars", "--mute-audio", "--window-size=\(VW),\(VH)", "about:blank"]
chrome.standardError = FileHandle.nullDevice
try chrome.run()
defer { chrome.terminate() }

func getJSON(_ path: String) -> Any? {
    guard let d = try? Data(contentsOf: URL(string: "http://127.0.0.1:\(port)\(path)")!) else { return nil }
    return try? JSONSerialization.jsonObject(with: d)
}
var wsURL: String?
for _ in 0..<50 {
    if let list = getJSON("/json/list") as? [[String: Any]], let p = list.first(where: { $0["type"] as? String == "page" }) {
        wsURL = p["webSocketDebuggerUrl"] as? String; break
    }
    Thread.sleep(forTimeInterval: 0.2)
}
guard let ws = wsURL else { fatalError("Chrome did not start") }

// --- DevTools protocol (request/response by id; events are ignored) ---
let task = URLSession.shared.webSocketTask(with: URL(string: ws)!)
task.maximumMessageSize = 64 << 20
task.resume()
var nextId = 0
@discardableResult
func send(_ method: String, _ params: [String: Any] = [:]) -> [String: Any] {
    nextId += 1
    let id = nextId
    let body = try! JSONSerialization.data(withJSONObject: ["id": id, "method": method, "params": params])
    let sem = DispatchSemaphore(value: 0)
    task.send(.string(String(data: body, encoding: .utf8)!)) { _ in sem.signal() }
    sem.wait()
    while true {
        var msg: URLSessionWebSocketTask.Message?
        let s2 = DispatchSemaphore(value: 0)
        task.receive { r in msg = try? r.get(); s2.signal() }
        s2.wait()
        guard case .string(let text)? = msg,
              let obj = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else { continue }
        if obj["id"] as? Int == id {
            if let err = obj["error"] { print("CDP error \(method): \(err)") }
            return obj["result"] as? [String: Any] ?? [:]
        }
    }
}
@discardableResult
func eval(_ js: String) -> Any? {
    let r = send("Runtime.evaluate", ["expression": js, "awaitPromise": true, "returnByValue": true])
    return (r["result"] as? [String: Any])?["value"]
}
func wait(_ s: Double) { Thread.sleep(forTimeInterval: s) }
func jsString(_ s: String) -> String { String(data: try! JSONSerialization.data(withJSONObject: [s]), encoding: .utf8)!.dropFirst().dropLast().description }

func screenshot() -> Data {
    let r = send("Page.captureScreenshot", ["format": "jpeg", "quality": 88])
    guard let b64 = r["data"] as? String, let d = Data(base64Encoded: b64) else { fatalError("no screenshot") }
    return d
}
func save(_ d: Data, _ name: String) { try! d.write(to: URL(fileURLWithPath: "\(outDir)/\(name)")) }

send("Page.enable")
send("Emulation.setDeviceMetricsOverride", ["width": VW, "height": VH, "deviceScaleFactor": SCALE, "mobile": true])
send("Emulation.setUserAgentOverride", ["userAgent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"])
send("Page.navigate", ["url": base])
wait(3)
eval("document.fonts.ready.then(() => true)")
eval("document.getElementById('langSelect').value = \(jsString(pageLang)); changeLanguage(\(jsString(pageLang))); true")
wait(0.8)
save(screenshot(), "title.jpg")

// --- Envelope: a virtual clock for the page's timers and animations ---
// setTimeout callbacks are queued and run when the clock passes them; every animation is paused and set to
// (clock - the moment it appeared). setInterval is disabled so the falling hearts don't pile up between frames.
eval("""
(() => {
  window.__vt = { t: 0, timers: [], born: new Map(), realTimeout: window.setTimeout.bind(window) };
  window.setTimeout = (fn, d) => { __vt.timers.push({ at: __vt.t + (d || 0) / 1000, fn }); return 0; };
  window.setInterval = () => 0;
  const reg = at => { document.body.offsetHeight; for (const a of document.getAnimations()) if (!__vt.born.has(a)) __vt.born.set(a, at); };
  window.__step = t => {
    for (const tm of __vt.timers.sort((a, b) => a.at - b.at)) if (!tm.done && tm.at <= t) { tm.done = true; __vt.t = tm.at; tm.fn(); reg(tm.at); }
    __vt.t = t;
    for (const a of document.getAnimations()) {
      if (!__vt.born.has(a)) __vt.born.set(a, t);
      a.pause(); a.currentTime = Math.max(0, (t - __vt.born.get(a)) * 1000);
    }
    return true;
  };
  reg(0); openEnvelope(); reg(0);
  return true;
})()
""")
let envFrames = Int(ENVELOPE_SECONDS * FPS)
for i in 0..<envFrames {
    // Wait two frames so the new state is painted; the real-time fallback covers a headless tab that skips a frame
    eval("__step(\(Double(i) / FPS)); new Promise(r => { requestAnimationFrame(() => requestAnimationFrame(r)); __vt.realTimeout(r, 250); })")
    save(screenshot(), String(format: "envelope/%04d.jpg", i))
}
print("\(lang): \(envFrames) envelope frames")

// --- Opened page: no fixed overlays, carousel without snapping, RSVP filled in ---
let a = RSVP[lang]!
eval("""
(() => {
  // Transitions jump to their end; the endless animations (heartbeat, shimmer) run again in real time
  document.getAnimations().forEach(a => { try { a.finish(); } catch (e) { a.play(); } });
  document.head.insertAdjacentHTML('beforeend', '<style>.lang-switcher,.back-to-top,#envelope-wrapper,#falling-hearts-container{display:none!important}.carousel-wrapper{scroll-snap-type:none!important;scroll-behavior:auto!important}html{scroll-behavior:auto!important}</style>');
  const set = (id, v) => { const e = document.getElementById(id); e.value = v; e.dispatchEvent(new Event('change', { bubbles: true })); };
  const pick = (name, v) => { const e = document.querySelector(`input[name="${name}"][value="${v}"]`); e.checked = true; e.dispatchEvent(new Event('change', { bubbles: true })); };
  set('guestName', \(jsString(a.name))); set('contactInfo', \(jsString(a.contact)));
  pick('guestSide', '新娘'); pick('attend', 'yes');
  set('guestCount', '2'); set('vegCount', '1份');
  set('cakeOption', '台北結婚喜宴現場領取');
  document.getElementById('kinmenCheck').checked = true;
  set('wishesMsg', \(jsString(a.msg)));
  return true;
})()
""")
wait(0.8)

// Gallery: scroll the section into view, then slide the carousel from the first photo to the last
let galleryTop = eval("Math.round(document.querySelector('.gallery-section').getBoundingClientRect().top + scrollY)") as? Int ?? 0
eval("window.scrollTo(0, \(galleryTop - 40)); true")
wait(0.5)
let galFrames = Int(GALLERY_SECONDS * FPS)
for i in 0..<galFrames {
    // Hold on the first photo, glide (ease in-out), then hold on the last
    let x = min(1, max(0, (Double(i) / Double(galFrames - 1) - 0.12) / 0.76))
    let e = x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    eval("(() => { const c = document.querySelector('.carousel-wrapper'); c.scrollLeft = (c.scrollWidth - c.clientWidth) * \(e); return new Promise(r => { requestAnimationFrame(() => requestAnimationFrame(r)); setTimeout(r, 250); }); })()")
    save(screenshot(), String(format: "gallery/%04d.jpg", i))
}
eval("document.querySelector('.carousel-wrapper').scrollLeft = 0; true")
print("\(lang): \(galFrames) gallery frames")

// Whole page: viewport screenshots stitched at their real scroll offsets
let pageH = eval("document.documentElement.scrollHeight") as? Int ?? VH
let ctx = CGContext(data: nil, width: VW * SCALE, height: pageH * SCALE, bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
var y = 0
while true {
    eval("window.scrollTo(0, \(y)); true")
    wait(0.35)
    let real = eval("Math.round(scrollY)") as? Int ?? y
    let d = screenshot()
    guard let src = CGImageSourceCreateWithData(d as CFData, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { fatalError("bad tile") }
    // CG origin is bottom-left: a tile at CSS offset `real` covers [pageH - real - VH, pageH - real] in page pixels
    ctx.draw(img, in: CGRect(x: 0, y: (pageH - real - VH) * SCALE, width: VW * SCALE, height: VH * SCALE))
    if real + VH >= pageH { break }
    y = real + VH
}
let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.88])!.write(to: URL(fileURLWithPath: "\(outDir)/page.jpg"))

// Section tops (CSS px) for the renderer's camera moves
let tops = eval("""
(() => {
  const top = s => { const e = document.querySelector(s); return Math.round(e.getBoundingClientRect().top + scrollY); };
  const bottom = s => { const e = document.querySelector(s); return Math.round(e.getBoundingClientRect().bottom + scrollY); };
  return JSON.stringify({ height: document.documentElement.scrollHeight, viewport: \(VH), scale: \(SCALE),
    hero: top('.hero'), countdown: bottom('#countdown'), gallery: top('.gallery-section'), calendar: top('.calendar-box'),
    buttons: bottom('.btn-group'), form: top('#formWrapper'), formEnd: bottom('#formWrapper'), teaser: top('.game-teaser-box') });
})()
""") as? String ?? "{}"
try! tops.write(toFile: "\(outDir)/page.json", atomically: true, encoding: .utf8)
print("\(lang): page \(pageH) px, \(tops)")

// Captures phone screenshots of the wedding party app for the promo video, using headless Google Chrome
// through the DevTools protocol (390×844 viewport at 3×, iPhone user agent).
// The app runs in test mode, so it reads the test data in Firebase, not the live wedding.
// The real couple's names are replaced on screen with sample names before every capture.
// The TEST badge and the add-to-home-screen prompt are hidden.
// Usage: swift tools/capture-app.swift <en|ja|zh> <app base URL with ?test=<code>> tools/promo-shots
import Foundation

let args = CommandLine.arguments
let lang = args[1], base = args[2], outDir = args[3]
let appLang = lang == "zh" ? "zh-Hant" : lang
let port = 9333

// Sample names per language (the order matters: the joined game title first)
let NAMES: [String: [(String, String)]] = [
    "zh": [("凱銘詠萱", "阿豪阿婷"), ("凱銘", "家豪"), ("詠萱", "雅婷")],
    "ja": [("凱銘詠萱", "健太と美咲の"), ("凱銘", "健太"), ("詠萱", "美咲")],
    "en": [("凱銘詠萱", "Daniel & Emily's"), ("凱銘", "Daniel"), ("詠萱", "Emily")]
]
let GUEST: [String: String] = ["zh": "小美", "ja": "小美", "en": "Amy"]

// --- Chrome ---
let profile = NSTemporaryDirectory() + "promo-chrome-\(lang)"
try? FileManager.default.removeItem(atPath: profile)
let chrome = Process()
chrome.executableURL = URL(fileURLWithPath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")
chrome.arguments = ["--headless=new", "--remote-debugging-port=\(port)", "--user-data-dir=\(profile)", "--no-first-run",
                    "--hide-scrollbars", "--mute-audio", "--window-size=390,844", "about:blank"]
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
func eval(_ js: String) { send("Runtime.evaluate", ["expression": js, "awaitPromise": true]) }
func wait(_ s: Double) { Thread.sleep(forTimeInterval: s) }

send("Page.enable")
send("Emulation.setDeviceMetricsOverride", ["width": 390, "height": 844, "deviceScaleFactor": 3, "mobile": true])
send("Emulation.setUserAgentOverride", ["userAgent": "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"])

// Before any page script: a guest who already has three stamps, and the name replacement
let pairs = NAMES[lang]!.map { "[\(jsString($0.0)),\(jsString($0.1))]" }.joined(separator: ",")
func jsString(_ s: String) -> String { String(data: try! JSONSerialization.data(withJSONObject: [s]), encoding: .utf8)!.dropFirst().dropLast().description }
let boot = """
(() => {
  if (!localStorage.getItem('wd_s_test'))
    localStorage.setItem('wd_s_test', JSON.stringify({ name: \(jsString(GUEST[lang]!)), stamps: { game: 1, draw: 1, wish: 1 }, draws: 5, album: [], printed: false, myW: [] }));
  localStorage.setItem('wd_pwa', JSON.stringify({ done: true }));   // no add-to-home-screen prompt
  document.addEventListener('DOMContentLoaded', () => document.head.insertAdjacentHTML('beforeend', '<style>#tbadge{display:none!important}</style>'));
  const P = [\(pairs)];
  const fix = s => P.reduce((a, [f, t]) => a.split(f).join(t), s);
  const walk = n => {
    if (n.nodeType === 3) { const v = fix(n.nodeValue); if (v !== n.nodeValue) n.nodeValue = v; return; }
    if (n.nodeType !== 1) return;
    for (const a of ['placeholder', 'title', 'alt', 'aria-label']) if (n.hasAttribute && n.hasAttribute(a)) n.setAttribute(a, fix(n.getAttribute(a)));
    n.childNodes.forEach(walk);
  };
  new MutationObserver(ms => ms.forEach(m => { if (m.type === 'characterData') walk(m.target); else m.addedNodes.forEach(walk); }))
    .observe(document, { childList: true, subtree: true, characterData: true });
})();
"""
send("Page.addScriptToEvaluateOnNewDocument", ["source": boot])

func shot(_ name: String) {
    let r = send("Page.captureScreenshot", ["format": "jpeg", "quality": 90])
    guard let b64 = r["data"] as? String, let d = Data(base64Encoded: b64) else { print("no image for \(name)"); return }
    try! d.write(to: URL(fileURLWithPath: "\(outDir)/\(lang)-\(name).jpg"))
    print("\(lang)-\(name).jpg")
}

let sep = base.contains("?") ? "&" : "?"
send("Page.navigate", ["url": "\(base)\(sep)lang=\(appLang)"])
wait(6)
eval("document.querySelectorAll('.modal.on .x, .modal.open .close').forEach(b => b.click())")
shot("home")
// Home scrolled to the welcome card with the stamp rally
eval("(() => { const h = [...document.querySelectorAll('h2')].find(e => e.offsetParent); if (h) window.scrollTo(0, h.getBoundingClientRect().top + scrollY - 40); })()")
wait(1.5)
shot("home2")
for view in ["draw", "wish", "fort", "photo"] {
    eval("document.querySelector('[data-go=\(view)]').click(); window.scrollTo(0, 0)")
    wait(1.5)
    // Scroll the feature's own card to the top (the shared header is already shown on the home screen)
    eval("(() => { const h = [...document.querySelectorAll('h2')].find(e => e.offsetParent); if (h) window.scrollTo(0, h.getBoundingClientRect().top + scrollY - 40); })()")
    wait(1.5)
    shot(view)
}
// The admin console needs a sign-in, so its screenshots (`<lang>-admin.jpg`) are kept from the earlier capture

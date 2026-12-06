// Synthesizes the soundtrack of the wedding app promo video (tools/make-promo.swift) as a 16-bit stereo WAV.
// Everything is generated in code, so the studio owns the music outright (no third-party tracks).
//
//   0.00 s  Helios Studios logo sting (a port of Jumpman's SfxBank.LogoSting, 2.7 s); no music under the logo
//   2.70 s  music in D major at 93 BPM (one bar = 2.58 s), so the cuts fall on bar lines:
//           bars 0-9   app scenes: piano arpeggios, string pad, then a bell melody from bar 2
//           bar  10    "LOVE RUN" title card: build-up with a riser and a drum fill
//           bars 11-17 gameplay: the same theme with a light beat, bass and plucked arpeggios
//  49.16 s  the logo sting again for the outro logo, then a soft closing chord
// The cue times must match the timeline in tools/make-promo.swift.
// With "-invite" it writes the shorter cut for the invitation video (tools/make-invite-promo.swift):
// the logo sting, bars 0-9 only (no game build-up or groove), then the outro sting at 28.50 s; 33.50 s in all.
// Usage: swift tools/make-promo-music.swift <out.wav> [-invite]
import Foundation

let RATE = 44100
let INVITE = CommandLine.arguments.contains("-invite")
let MUSIC_START = 2.7
let BAR = 2.58                       // 4 beats at ~93 BPM
let BEAT = BAR / 4
let OUTRO = INVITE ? MUSIC_START + 10 * BAR : 49.16
let TOTAL = OUTRO + 5.0
let N = Int(TOTAL * Double(RATE))
let TAU = 2 * Double.pi

var L = [Float](repeating: 0, count: N), R = [Float](repeating: 0, count: N)
var sendL = [Float](repeating: 0, count: N), sendR = [Float](repeating: 0, count: N)   // reverb bus

func smooth(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
    let t = min(1, max(0, (x - e0) / (e1 - e0))); return t * t * (3 - 2 * t)
}
func midi(_ m: Double) -> Double { 440 * pow(2, (m - 69) / 12) }

/// Adds a mono voice at time `at` with stereo pan (-1…1), dry level and reverb send
func add(_ at: Double, _ len: Double, pan: Double, gain: Double, send: Double, _ f: (Double) -> Double) {
    let i0 = max(0, Int(at * Double(RATE))), i1 = min(N, Int((at + len) * Double(RATE)))
    guard i1 > i0 else { return }
    let gl = Float(gain * sqrt((1 - pan) / 2)), gr = Float(gain * sqrt((1 + pan) / 2))
    let sl = Float(send * sqrt((1 - pan) / 2)), sr = Float(send * sqrt((1 + pan) / 2))
    for i in i0..<i1 {
        let v = Float(f(Double(i) / Double(RATE) - at))
        L[i] += v * gl; R[i] += v * gr
        sendL[i] += v * sl; sendR[i] += v * sr
    }
}

// --- Instruments ---
/// Piano-like tone: decaying harmonics with a touch of stretch; higher notes ring shorter
func piano(_ at: Double, _ m: Double, vel: Double, pan: Double = 0) {
    let f = midi(m), decay = 1.6 * pow(440 / f, 0.35)
    add(at, decay * 4, pan: pan, gain: 0.16 * vel, send: 0.10 * vel) { t in
        var v = 0.0
        for h in 1...6 {
            let hf = f * Double(h) * sqrt(1 + 0.0004 * Double(h * h))
            v += sin(TAU * hf * t) * exp(-t / (decay / pow(Double(h), 0.7))) / pow(Double(h), 1.4)
        }
        return v * min(1, t * 300)
    }
}

/// Bell / celesta for the melody
func bell(_ at: Double, _ m: Double, len: Double, vel: Double, pan: Double = 0.15) {
    let f = midi(m)
    add(at, max(1.6, len + 1.2), pan: pan, gain: 0.13 * vel, send: 0.16 * vel) { t in
        let p = TAU * f * t
        let env = min(1, t * 250) * exp(-t / (0.55 + len * 0.5))
        return (sin(p) * 0.75 + sin(p * 2.01) * 0.18 + sin(p * 3.98) * 0.07 + sin(p * 0.5) * 0.12) * env
    }
}

/// Soft string pad: detuned voices with a slow swell, one chord per call
func pad(_ at: Double, _ notes: [Double], len: Double, vel: Double) {
    for (k, m) in notes.enumerated() {
        let f = midi(m), pan = Double(k) / Double(max(1, notes.count - 1)) * 1.2 - 0.6
        add(at, len + 0.8, pan: pan, gain: 0.05 * vel, send: 0.06 * vel) { t in
            let env = smooth(0, 0.45, t) * (1 - smooth(len - 0.1, len + 0.7, t))
            let vib = 1 + sin(TAU * 4.8 * t) * 0.0018
            let v = sin(TAU * f * 0.997 * vib * t) + sin(TAU * f * 1.003 * t) + sin(TAU * f * 2 * t) * 0.22 + sin(TAU * f * 3 * t) * 0.08
            return v * env
        }
    }
}

/// Plucked arpeggio note for the gameplay section
func pluck(_ at: Double, _ m: Double, vel: Double, pan: Double) {
    let f = midi(m)
    add(at, 0.6, pan: pan, gain: 0.085 * vel, send: 0.05 * vel) { t in
        let env = min(1, t * 400) * exp(-t / 0.16)
        return (sin(TAU * f * t) + sin(TAU * f * 2 * t) * 0.35 + sin(TAU * f * 3 * t) * 0.15) * env
    }
}

/// Bass kept at or above D3 (147 Hz) with strong harmonics, so it still reads on phone speakers
func bass(_ at: Double, _ m: Double, len: Double, vel: Double) {
    let f = midi(m)
    add(at, len + 0.2, pan: 0, gain: 0.12 * vel, send: 0) { t in
        let env = min(1, t * 200) * exp(-t / 0.9) * (1 - smooth(len - 0.05, len + 0.15, t))
        return (sin(TAU * f * t) + sin(TAU * f * 2 * t) * 0.45 + sin(TAU * f * 3 * t) * 0.2) * env
    }
}

var noiseSeed: UInt64 = 0x9E3779B97F4A7C15
func noise() -> Double { noiseSeed = noiseSeed &* 6364136223846793005 &+ 1442695040888963407; return Double(Int64(bitPattern: noiseSeed >> 11)) / Double(1 << 52) - 1 }

func kick(_ at: Double, vel: Double) {
    add(at, 0.35, pan: 0, gain: 0.30 * vel, send: 0) { t in
        let ph = TAU * (55 * t + (170 - 55) * 0.045 * (1 - exp(-t / 0.045)))
        return sin(ph) * exp(-t / 0.13) + (t < 0.004 ? noise() * 0.4 : 0)
    }
}
func clap(_ at: Double, vel: Double) {
    var lp = 0.0
    add(at, 0.3, pan: 0.05, gain: 0.11 * vel, send: 0.10 * vel) { t in
        let n = noise(); lp += (n - lp) * 0.25
        let bursts = [0.0, 0.011, 0.022].map { d in t >= d ? exp(-(t - d) / (d == 0.022 ? 0.09 : 0.008)) : 0 }.reduce(0, +)
        return (n - lp) * bursts
    }
}
func hat(_ at: Double, vel: Double, pan: Double = 0.35) {
    var lp = 0.0
    add(at, 0.08, pan: pan, gain: 0.05 * vel, send: 0.01) { t in
        let n = noise(); lp += (n - lp) * 0.6
        return (n - lp) * exp(-t / 0.022)
    }
}
func riser(_ at: Double, len: Double) {
    var lp = 0.0
    add(at, len, pan: 0, gain: 0.10, send: 0.12) { t in
        let x = t / len
        lp += (noise() - lp) * (0.02 + 0.4 * x * x)
        return lp * smooth(0, 1, x) * (1 - smooth(0.96, 1, x)) * 1.6
    }
}

// --- Logo sting (port of Jumpman SfxBank.LogoSting; timed to the logo: emblem 0.15 s, sun lands 0.58 s,
//     light sweep 1.05 s, fade 2.2-2.7 s) ---
func logoSting(_ at: Double, gain: Double) {
    let D4 = 293.66, Fs4 = 369.99, A4 = 440.0, D5 = 587.33
    let harp = [D5, 739.99, 880, 1174.66, 1479.98, 1760]
    let glints = [2349.32, 1760, 2959.96, 2349.32]
    let padF = [D4, Fs4, A4, D5]
    let length = 2.7, n = Int(length * Double(RATE))
    var data = [Double](repeating: 0, count: n)
    var swellLp = 0.0, airLp = 0.0, airPrev = 0.0
    func hit(_ t: Double, _ a: Double, _ decay: Double) -> Double { let d = t - a; return d < 0 ? 0 : min(1, d * 200) * exp(-d * 3 / decay) }
    func bellOsc(_ p: Double) -> Double { sin(p) * 0.7 + sin(p * 2.01) * 0.2 + sin(p * 3.98) * 0.1 }
    for i in 0..<n {
        let t = Double(i) / Double(RATE)
        var v = 0.0
        let rise = smooth(0.02, 0.6, t)
        let swellEnv = t < 0.6 ? rise : exp(-(t - 0.6) / 0.12)
        let w = noise()
        swellLp += (w - swellLp) * (0.01 + (0.2 - 0.01) * rise)
        v += swellLp * swellEnv * 0.9
        v += hit(t, 0.58, 0.7) * (bellOsc(TAU * D4 * (t - 0.58)) * 0.32 + sin(TAU * 146.83 * (t - 0.58)) * 0.22)
        for (k, f) in harp.enumerated() {
            let a = 0.56 + Double(k) * 0.07, ph = TAU * f * (t - a)
            v += hit(t, a, 0.4) * (sin(ph) + sin(ph * 2) * 0.25) * (0.12 + Double(k) * 0.012)
        }
        for (k, f) in glints.enumerated() {
            let a = 1.02 + Double(k) * 0.13
            v += hit(t, a, 0.3) * bellOsc(TAU * f * (t - a)) * (0.09 - Double(k) * 0.012)
        }
        let air = sin(Double.pi * min(1, max(0, (t - 0.95) / 0.8)))
        airLp += (w - airLp) * 0.5
        v += (airLp - airPrev) * air * 0.05
        airPrev = airLp
        let padEnv = smooth(0.55, 1.2, t) * (1 - smooth(2.05, length, t))
        if padEnv > 0 {
            let vib = 1 + sin(TAU * 5 * t) * 0.002
            v += padF.reduce(0) { $0 + sin(TAU * $1 * 0.9975 * vib * t) + sin(TAU * $1 * 1.0025 * t) } * padEnv * 0.045
        }
        data[i] = v
    }
    let peak = data.map(abs).max() ?? 1
    let tail = Double(RATE / 100)
    let i0 = Int(at * Double(RATE))
    for i in 0..<n where i0 + i < N {
        let v = Float(data[i] / peak * gain * min(1, Double(n - 1 - i) / tail))
        L[i0 + i] += v; R[i0 + i] += v
        sendL[i0 + i] += v * 0.25; sendR[i0 + i] += v * 0.25
    }
}

// --- Score ---
// MIDI: D4 = 62. Chords I-V-vi-IV in D major, voiced around D4-A4
let CHORDS: [[Double]] = [[62, 66, 69], [61, 64, 69], [62, 66, 71], [62, 67, 71]]   // D, A, Bm, G
let ROOTS: [Double] = [50, 57, 59, 55]                                                  // D3, A3, B3, G3
func barTime(_ b: Double) -> Double { MUSIC_START + b * BAR }

// Melody over 8 bars (bar, beat, MIDI, beats)
let MELODY: [(Int, Double, Double, Double)] = [
    (0, 0, 78, 2), (0, 2, 76, 1), (0, 3, 74, 1),
    (1, 0, 76, 2.5), (1, 3, 69, 1),
    (2, 0, 74, 1), (2, 1, 76, 1), (2, 2, 78, 1), (2, 3, 81, 1),
    (3, 0, 79, 2), (3, 2, 78, 1), (3, 3, 76, 1),
    (4, 0, 78, 1.5), (4, 1.5, 81, 0.5), (4, 2, 83, 1), (4, 3, 81, 1),
    (5, 0, 76, 3),
    (6, 0, 74, 1), (6, 1, 78, 1), (6, 2, 83, 1), (6, 3, 81, 1),
    (7, 0, 79, 1), (7, 1, 78, 1), (7, 2, 76, 2)
]

// Bars 0-9: app scenes
for b in 0..<10 {
    let c = CHORDS[b % 4], t0 = barTime(Double(b))
    let fadeIn = b == 0 ? 0.6 : 1.0
    pad(t0, c, len: BAR, vel: fadeIn)
    // Rolling piano arpeggio in eighths: root, fifth, octave, third…
    let arp = [c[0] - 12, c[2] - 12, c[0], c[1], c[2], c[1], c[0], c[2] - 12]
    for (k, m) in arp.enumerated() {
        piano(t0 + Double(k) * BEAT / 2, m, vel: (k == 0 ? 0.95 : 0.7) * fadeIn, pan: k % 2 == 0 ? -0.25 : 0.25)
    }
    bass(t0, ROOTS[b % 4], len: BAR, vel: 0.5 * fadeIn)
}
for (bar, beat, m, beats) in MELODY {
    for rep in 0..<1 {
        let b = 2 + bar + rep * 8
        bell(barTime(Double(b)) + beat * BEAT, Double(m), len: beats * BEAT, vel: 0.9)
    }
}

// Bar 10: build-up into the game (Em - A); the invitation cut goes straight to the outro instead
if !INVITE {
    let t0 = barTime(10)
    pad(t0, [64, 67, 71], len: BAR / 2, vel: 1)
    pad(t0 + BAR / 2, [64, 69, 73], len: BAR / 2, vel: 1.1)
    for k in 0..<8 { piano(t0 + Double(k) * BEAT / 2, [64, 67, 71, 76, 69, 73, 76, 81][k], vel: 0.6 + Double(k) * 0.04, pan: k % 2 == 0 ? -0.3 : 0.3) }
    riser(t0, len: BAR)
    for k in 0..<8 { clap(t0 + BAR / 2 + Double(k) * BEAT / 4, vel: 0.35 + Double(k) * 0.08) }
}

// Bars 11-17: gameplay groove
for b in 11..<18 where !INVITE {
    let c = CHORDS[(b - 11) % 4], t0 = barTime(Double(b))
    let last = b == 17
    pad(t0, c, len: BAR, vel: 0.8)
    bass(t0, ROOTS[(b - 11) % 4], len: BEAT * 1.5, vel: 0.8)
    bass(t0 + BEAT * 2, ROOTS[(b - 11) % 4], len: BEAT * 1.5, vel: 0.7)
    for beat in 0..<4 {
        let tb = t0 + Double(beat) * BEAT
        if beat % 2 == 0 { kick(tb, vel: 0.9) } else { clap(tb, vel: 0.8) }
        hat(tb + BEAT / 2, vel: 0.9)
        hat(tb, vel: 0.45, pan: -0.3)
    }
    let arp = [c[0] + 12, c[1] + 12, c[2] + 12, c[1] + 12]
    for k in 0..<8 { pluck(t0 + Double(k) * BEAT / 2, arp[k % 4], vel: 0.9, pan: k % 2 == 0 ? -0.35 : 0.35) }
    if last { break }
}
for (bar, beat, m, beats) in MELODY where bar < 6 && !INVITE {
    let b = 11 + bar
    bell(barTime(Double(b)) + beat * BEAT, Double(m), len: beats * BEAT, vel: 0.95, pan: -0.1)
    piano(barTime(Double(b)) + beat * BEAT, Double(m) - 12, vel: 0.55, pan: 0.2)
}
// Last game bar lands on D and lets it ring into the outro
if !INVITE { piano(barTime(17), 74, vel: 0.8); piano(barTime(17), 78, vel: 0.7); piano(barTime(17), 81, vel: 0.7) }

// Music fades out just before the outro logo, so the sting is heard on its own
let fadeA = Int((OUTRO - 0.7) * Double(RATE)), fadeB = Int((OUTRO - 0.05) * Double(RATE))
for i in fadeA..<N {
    let g = Float(i >= fadeB ? 0 : 1 - smooth(Double(fadeA), Double(fadeB), Double(i)))
    L[i] *= g; R[i] *= g; sendL[i] *= g; sendR[i] *= g
}

// Logo stings: intro and outro
logoSting(0, gain: 0.55)
logoSting(OUTRO, gain: 0.55)

// Closing chord after the outro sting
do {
    let t0 = OUTRO + 2.55
    pad(t0, [62, 66, 69, 74], len: TOTAL - t0 - 0.5, vel: 0.7)
    for (k, m) in [62.0, 69, 74, 78, 81, 86].enumerated() { piano(t0 + Double(k) * 0.11, m, vel: 0.55, pan: Double(k) * 0.12 - 0.3) }
}

// --- Reverb (Schroeder: four combs and two allpasses per channel on the send bus) ---
func reverb(_ x: [Float], _ offset: Int) -> [Float] {
    let combs = [1557, 1617, 1491, 1422].map { $0 + offset }, allp = [225, 556].map { $0 + offset / 2 }
    var out = [Float](repeating: 0, count: x.count)
    for d in combs {
        var buf = [Float](repeating: 0, count: d), idx = 0, lp: Float = 0
        for i in 0..<x.count {
            let y = buf[idx]
            lp = y * 0.75 + lp * 0.25
            buf[idx] = x[i] + lp * 0.84
            idx = (idx + 1) % d
            out[i] += y * 0.25
        }
    }
    for d in allp {
        var buf = [Float](repeating: 0, count: d), idx = 0
        for i in 0..<out.count {
            let b = buf[idx], y = -out[i] + b
            buf[idx] = out[i] + b * 0.5
            idx = (idx + 1) % d
            out[i] = y
        }
    }
    return out
}
let wetL = reverb(sendL, 0), wetR = reverb(sendR, 23)
for i in 0..<N { L[i] += wetL[i] * 0.9; R[i] += wetR[i] * 0.9 }

// --- Master: gentle soft-clip, normalize to -1 dBFS, short fades at both ends ---
var peak: Float = 0
for i in 0..<N { L[i] = tanhf(L[i] * 1.1); R[i] = tanhf(R[i] * 1.1); peak = max(peak, abs(L[i]), abs(R[i])) }
let norm = 0.89 / max(peak, 1e-6)
let edge = RATE / 50
var pcm = [Int16](repeating: 0, count: N * 2)
for i in 0..<N {
    let e = Float(min(1, Double(min(i, N - 1 - i)) / Double(edge)))
    pcm[2 * i] = Int16(max(-1, min(1, L[i] * norm * e)) * 32767)
    pcm[2 * i + 1] = Int16(max(-1, min(1, R[i] * norm * e)) * 32767)
}

// --- WAV ---
var wav = Data()
func u32(_ v: UInt32) { var x = v.littleEndian; wav.append(Data(bytes: &x, count: 4)) }
func u16(_ v: UInt16) { var x = v.littleEndian; wav.append(Data(bytes: &x, count: 2)) }
let bytes = UInt32(pcm.count * 2)
wav.append("RIFF".data(using: .ascii)!); u32(36 + bytes); wav.append("WAVE".data(using: .ascii)!)
wav.append("fmt ".data(using: .ascii)!); u32(16); u16(1); u16(2); u32(UInt32(RATE)); u32(UInt32(RATE * 4)); u16(4); u16(16)
wav.append("data".data(using: .ascii)!); u32(bytes)
pcm.withUnsafeBufferPointer { wav.append(Data(buffer: $0)) }
try! wav.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("wrote \(CommandLine.arguments[1]) (\(TOTAL) s)")

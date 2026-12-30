// Il suono dell'intro, composto da zero: niente campioni. Gli strumenti sono quelli dell'intro di Skydeck.
// Uso: swiftc -O Suoni/intro.swift -o <tmp>/intro && <tmp>/intro Risorse/intro.m4a
// I tempi sono quelli di IntroTime in Sources/Meda/IntroScene.swift.
import AVFoundation

let rate = 48000.0, length = 9.0
let count = Int(rate * length)
let tau = 2 * Double.pi
struct Bus { var l = [Double](repeating: 0, count: count), r = [Double](repeating: 0, count: count) }
var dry = Bus(), wet = Bus()   // wet goes through the reverb only

func hz(_ midi: Double) -> Double { 440 * pow(2, (midi - 69) / 12) }
func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t)
}
/// pan -1...1, equal power. `send` is the share that goes to the reverb.
func add(_ i: Int, _ v: Double, pan: Double, send: Double) {
    guard i >= 0, i < count else { return }
    let a = (pan + 1) * .pi / 4, l = v * cos(a), r = v * sin(a)
    dry.l[i] += l; dry.r[i] += r
    wet.l[i] += l * send; wet.r[i] += r * send
}
var seed: UInt64 = 7
func noise() -> Double {
    seed = seed &* 6364136223846793005 &+ 1442695040888963407
    return Double(Int64(bitPattern: seed) >> 11) / Double(1 << 52)
}

/// A glass bar struck softly: the upper partials ring briefly, the body stays.
func bell(_ at: Double, _ midi: Double, gain: Double, pan: Double, ring: Double = 1.6, bright: Double = 1) {
    let f = hz(midi), start = Int(at * rate)
    let partials: [(Double, Double, Double)] = [(1, 1, 1), (2.001, 0.32, 0.62), (3.01, 0.13, 0.4),
                                                (4.17, 0.10, 0.2), (6.8, 0.05, 0.09)]
    for i in 0..<Int(min(ring * 4, length - at) * rate) {
        let t = Double(i) / rate
        var v = 0.0
        for (n, (ratio, level, life)) in partials.enumerated() where f * ratio < 16000 {
            v += sin(tau * f * ratio * t) * level * (n > 1 ? bright : 1) * exp(-t / (ring * life))
        }
        add(start + i, v * gain * (1 - exp(-t / 0.004)), pan: pan, send: 0.55)
    }
}

/// A warm chord voice: slightly detuned saws, whose harmonics open and close with `open`.
func pad(_ midi: Double, gain: Double, pan: Double, level: (Double) -> Double, open: (Double) -> Double) {
    for (n, cents) in [-7.0, 0.5, 6.0].enumerated() {
        let f = hz(midi + cents / 100), shift = Double(n) * 2.1 + midi
        for h in 1...14 where f * Double(h) < 9000 {
            let fh = f * Double(h), step = tau * fh / rate
            var phase = shift * Double(h)
            for i in 0..<count {
                phase += step
                let t = Double(i) / rate, e = level(t)
                if e < 1e-4 { continue }
                let cut = open(t), x = fh / cut
                add(i, sin(phase) / Double(h) / (1 + x * x * x) * e * gain * (1 + 0.12 * sin(tau * 0.31 * t + shift)),
                    pan: pan + Double(n - 1) * 0.35, send: 0.4)
            }
        }
    }
}

/// Air: noise through a moving band.
func air(from a: Double, to b: Double, gain: Double, level: (Double) -> Double, center: (Double) -> Double, q: Double,
         pan: (Double) -> Double) {
    var low = [0.0, 0.0], band = [0.0, 0.0]
    for i in Int(a * rate)..<Int(b * rate) {
        let t = Double(i) / rate, g = 2 * sin(.pi * min(center(t), 7000) / rate), p = pan(t)
        for c in 0..<2 {
            low[c] += g * band[c]
            band[c] += g * (noise() - low[c] - band[c] / q)
            add(i, band[c] * level(t) * gain, pan: c == 0 ? max(-1, p - 0.6) : min(1, p + 0.6), send: 0.35)
        }
    }
}

let firstPetal = 1.5, petalGap = 0.45, icon = 3.8, burst = 5.6
let length2 = length

// La luce si accende nel buio.
air(from: 0, to: 1.8, gain: 0.09, level: { smooth(0, 1.3, $0) * (1 - smooth(1.35, 1.8, $0)) },
    center: { 200 + 1500 * pow(smooth(0, 1.5, $0), 2) }, q: 1.6, pan: { _ in 0 })
bell(0.5, 81, gain: 0.032, pan: 0, ring: 1.5, bright: 0.4)
for (m, g) in [(38.0, 0.07), (45.0, 0.042)] {
    pad(m, gain: g, pan: 0, level: { smooth(0.2, 2.0, $0) * (1 - smooth(3.5, 4.0, $0)) }, open: { 180 + 260 * smooth(0.5, 3.5, $0) })
}
// Quattro petali, quattro note che salgono.
for (i, note) in [62.0, 66, 69, 73].enumerated() {
    let t = firstPetal + petalGap * Double(i), side = i % 2 == 0 ? -0.45 : 0.45
    bell(t + 0.08, note, gain: 0.065 + 0.006 * Double(i), pan: side)
    bell(t + 0.095, note + 12, gain: 0.016, pan: -side, ring: 0.9)
}
// L'icona: un accordo che chiede il successivo.
for (n, m) in [43.0, 50, 59, 62, 66, 69].enumerated() {
    pad(m, gain: n == 0 ? 0.085 : 0.05, pan: Double(n % 2 * 2 - 1) * 0.3,
        level: { smooth(3.4, 4.1, $0) * (1 - smooth(burst - 0.05, burst + 0.3, $0)) },
        open: { 350 + 1500 * smooth(3.6, 5.4, $0) })
}
bell(icon + 0.05, 78, gain: 0.05, pan: -0.3, ring: 1.8)
bell(icon + 0.14, 81, gain: 0.04, pan: 0.3, ring: 1.8)
// Un respiro, poi si apre: casa.
air(from: 4.8, to: burst + 0.04, gain: 0.07, level: { pow(smooth(4.8, burst, $0), 2.2) * (1 - smooth(burst - 0.01, burst + 0.04, $0)) },
    center: { 500 + 3400 * pow(smooth(4.8, burst, $0), 2) }, q: 1.3, pan: { _ in 0 })
for (n, m) in [38.0, 45, 54, 57, 64, 69, 74].enumerated() {
    pad(m, gain: n == 0 ? 0.11 : 0.055, pan: Double(n % 2 * 2 - 1) * 0.4,
        level: { smooth(burst - 0.02, burst + 0.12, $0) * exp(-max(0, $0 - burst - 0.3) / 1.3) * (1 - smooth(length2 - 1.2, length2 - 0.1, $0)) },
        open: { 400 + 2800 * smooth(burst - 0.02, burst + 0.1, $0) * exp(-max(0, $0 - burst) / 0.9) })
}
air(from: burst - 0.02, to: burst + 1.4, gain: 0.09, level: { smooth(burst - 0.02, burst + 0.05, $0) * exp(-max(0, $0 - burst) / 0.3) },
    center: { 500 + 3600 * exp(-max(0, $0 - burst) / 0.35) }, q: 1.0, pan: { _ in 0 })
for (i, note) in [81.0, 85, 86].enumerated() { bell(burst + 0.15 + 0.2 * Double(i), note, gain: 0.032 - 0.006 * Double(i), pan: Double(i - 1) * 0.5, ring: 1.0, bright: 0.7) }

// Reverb: eight delay lines feeding each other, losing the highs at every turn.
func reverb(_ input: Bus) -> Bus {
    let sizes = [1687, 1931, 2221, 2473, 2797, 3083, 3407, 3727]
    var lines = sizes.map { [Double](repeating: 0, count: $0) }, at = [Int](repeating: 0, count: 8)
    var dull = [Double](repeating: 0, count: 8), out = Bus()
    let keep = sizes.map { pow(10, -3 * Double($0) / rate / 3.4) }
    let late = Int(0.018 * rate)
    for i in 0..<count {
        let inL = i >= late ? input.l[i - late] : 0, inR = i >= late ? input.r[i - late] : 0
        var x = (0..<8).map { lines[$0][at[$0]] }
        for k in 0..<8 { dull[k] += 0.42 * (x[k] - dull[k]); x[k] = dull[k] * keep[k] }
        out.l[i] = x[0] + x[2] - x[4] + x[6]
        out.r[i] = x[1] + x[3] - x[5] + x[7]
        let mean = x.reduce(0, +) / 4
        for k in 0..<8 {
            lines[k][at[k]] = x[k] - mean + (k % 2 == 0 ? inL : inR) * 0.5
            at[k] = (at[k] + 1) % sizes[k]
        }
    }
    return out
}
let room = reverb(wet)

var peak = 0.0
for i in 0..<count {
    let end = 1 - smooth(length - 0.8, length - 0.02, Double(i) / rate)
    dry.l[i] = tanh((dry.l[i] + room.l[i] * 0.75) * 1.1) * end
    dry.r[i] = tanh((dry.r[i] + room.r[i] * 0.75) * 1.1) * end
    peak = max(peak, abs(dry.l[i]), abs(dry.r[i]))
}
let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count))!
buffer.frameLength = AVAudioFrameCount(count)
let level = 0.5 / peak   // -6 dB: present, never loud
for i in 0..<count {
    buffer.floatChannelData![0][i] = Float(dry.l[i] * level)
    buffer.floatChannelData![1][i] = Float(dry.r[i] * level)
}
do {
    let file = try AVAudioFile(forWriting: URL(fileURLWithPath: CommandLine.arguments[1]),
                               settings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: rate,
                                          AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 192000])
    try file.write(from: buffer)
}

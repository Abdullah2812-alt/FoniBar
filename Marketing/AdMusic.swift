// AdMusic.swift — musik orisinal untuk iklan Fonibar (120 BPM, 44 detik).
// Disintesis sepenuhnya lewat kode: bebas hak cipta.
//
// Kompilasi & jalankan:
//   swiftc -O AdMusic.swift -o /tmp/admusic && /tmp/admusic Fonibar-music.wav

import Foundation

let sampleRate = 48_000.0
let duration = 44.0
let count = Int(sampleRate * duration)
let beat = 0.5          // 120 BPM
let bar = 2.0

// Am – F – C – G, satu chord per bar.
let roots: [Double] = [110.00, 87.31, 130.81, 98.00]
let chords: [[Double]] = [
    [220.00, 261.63, 329.63],
    [174.61, 220.00, 261.63],
    [261.63, 329.63, 392.00],
    [196.00, 246.94, 293.66],
]

var pad = [Double](repeating: 0, count: count)
var pluck = [Double](repeating: 0, count: count)
var drums = [Double](repeating: 0, count: count)
var bass = [Double](repeating: 0, count: count)
var fx = [Double](repeating: 0, count: count)

func index(_ t: Double) -> Int { max(0, min(count - 1, Int(t * sampleRate))) }
var rng = SystemRandomNumberGenerator()
func noise() -> Double { Double.random(in: -1...1, using: &rng) }

// MARK: Pad — saw lembut (aditif), crossfade antar bar.
// Bar 18 (detik 36) = penutup: satu chord panjang sampai akhir.
for barIndex in 0..<19 {
    let start = Double(barIndex) * bar
    let chord = chords[barIndex % 4]
    let level: Double = barIndex < 4 ? 0.10 + 0.02 * Double(barIndex) : (barIndex >= 18 ? 0.20 : 0.15)
    let end = barIndex == 18 ? duration : start + bar + 0.6
    for i in index(start)..<index(end) {
        let t = Double(i) / sampleRate - start
        let attack = min(1, t / 0.35)
        let release = barIndex == 18 ? max(0, 1 - max(0, t - 1.5) / (duration - start - 2)) : max(0, min(1, (bar + 0.6 - t) / 0.6))
        var s = 0.0
        for note in chord {
            for detune in [-0.004, 0.0, 0.0045] {
                let f = note * (1 + detune)
                for k in 1...6 {
                    s += sin(2 * .pi * f * Double(k) * t + Double(k)) / Double(k * k)
                }
            }
        }
        pad[i] += s * level * attack * release / 9
    }
}

// MARK: Arpeggio pluck — 1/8, dari detik 4.
let arpPattern = [0, 1, 2, 1, 2, 0, 1, 2]
var step = 0
var tStep = 4.0
while tStep < 36 {
    let barIndex = Int(tStep / bar)
    let note = chords[barIndex % 4][arpPattern[step % 8]] * 2
    let level = tStep < 8 ? 0.07 : 0.09
    for i in index(tStep)..<index(tStep + 0.4) {
        let t = Double(i) / sampleRate - tStep
        let env = exp(-t / 0.11) * min(1, t / 0.004)
        pluck[i] += (sin(2 * .pi * note * t) + 0.35 * sin(4 * .pi * note * t)) * env * level
    }
    step += 1
    tStep += beat / 2
}

// MARK: Drum — kick, clap, hi-hat.
func kick(at start: Double, level: Double = 0.9) {
    var phase = 0.0
    for i in index(start)..<index(start + 0.45) {
        let t = Double(i) / sampleRate - start
        let f = 45 + 110 * exp(-t / 0.03)
        phase += 2 * .pi * f / sampleRate
        drums[i] += sin(phase) * exp(-t / 0.18) * level + (t < 0.003 ? noise() * 0.3 : 0)
    }
}

func clap(at start: Double) {
    var low = 0.0
    for i in index(start)..<index(start + 0.25) {
        let t = Double(i) / sampleRate - start
        let bursts = [0.0, 0.011, 0.022].reduce(0.0) { $0 + (t >= $1 ? exp(-(t - $1) / 0.012) : 0) }
        let n = noise()
        low += (n - low) * 0.2
        drums[i] += (n - low) * (bursts * 0.5 + exp(-t / 0.09)) * 0.22
    }
}

func hat(at start: Double, level: Double = 0.07) {
    var low = 0.0
    for i in index(start)..<index(start + 0.06) {
        let t = Double(i) / sampleRate - start
        let n = noise()
        low += (n - low) * 0.5
        drums[i] += (n - low) * exp(-t / 0.018) * level
    }
}

var b = 8.0
while b < 32 - 0.01 {
    kick(at: b)
    let inBar = (b - 8).truncatingRemainder(dividingBy: bar)
    if abs(inBar - 0.5) < 0.01 || abs(inBar - 1.5) < 0.01 { clap(at: b) }
    if b >= 26 { hat(at: b + beat / 2) }
    b += beat
}
// Breakdown 32–36: hanya hat ringan.
b = 32
while b < 36 { hat(at: b + beat / 2, level: 0.045); b += beat }

// MARK: Bass — 1/8 nada dasar, 8–32.
b = 8
while b < 32 {
    let root = roots[Int(b / bar) % 4] / 2
    for i in index(b)..<index(b + beat / 2) {
        let t = Double(i) / sampleRate - b
        let env = min(1, t / 0.005) * exp(-t / 0.2)
        bass[i] += (sin(2 * .pi * root * t) + 0.3 * sin(4 * .pi * root * t)) * env * 0.32
    }
    b += beat / 2
}

// MARK: Efek — riser, impact, whoosh.
func riser(from start: Double, to end: Double) {
    var low = 0.0
    var phase = 0.0
    for i in index(start)..<index(end) {
        let x = (Double(i) / sampleRate - start) / (end - start)
        let n = noise()
        low += (n - low) * (0.02 + 0.5 * x * x)
        phase += 2 * .pi * (200 + 1000 * x * x) / sampleRate
        fx[i] += (low * 0.6 + sin(phase) * 0.12) * x * x * 0.5
    }
}

func impact(at start: Double, level: Double = 0.8) {
    var low = 0.0
    for i in index(start)..<index(start + 2.0) {
        let t = Double(i) / sampleRate - start
        let n = noise()
        low += (n - low) * 0.03
        fx[i] += (sin(2 * .pi * (42 + 30 * exp(-t / 0.1)) * t) * exp(-t / 0.7) + low * exp(-t / 0.3) * 1.5) * level
    }
}

func whoosh(at center: Double) {
    var low = 0.0
    for i in index(center - 0.18)..<index(center + 0.08) {
        let t = Double(i) / sampleRate - (center - 0.18)
        let env = sin(.pi * min(1, t / 0.26))
        let n = noise()
        low += (n - low) * (0.05 + 0.3 * env)
        fx[i] += low * env * 0.22
    }
}

riser(from: 6, to: 8)
riser(from: 30.5, to: 32)
impact(at: 8)
impact(at: 32, level: 0.6)
impact(at: 36)
// Transisi adegan Clipboard (daftar → kode) dan potongan cepat.
whoosh(at: 19.6)
for cut in stride(from: 27.0, through: 31.0, by: 1.0) { whoosh(at: cut) }

// MARK: Sidechain & reverb.
func duck(_ t: Double) -> Double {
    guard t >= 8, t < 32 else { return 1 }
    let since = (t - 8).truncatingRemainder(dividingBy: beat)
    return 1 - 0.6 * exp(-since / 0.12)
}

/// Reverb Schroeder sederhana: 4 comb paralel + 2 allpass.
func reverb(_ input: [Double], mix: Double) -> [Double] {
    let combs = [1557, 1617, 1491, 1422].map { $0 * 2 }
    var out = [Double](repeating: 0, count: input.count)
    for delay in combs {
        var buffer = [Double](repeating: 0, count: delay)
        var position = 0
        for i in 0..<input.count {
            let y = buffer[position]
            buffer[position] = input[i] + y * 0.82
            position = (position + 1) % delay
            out[i] += y / 4
        }
    }
    for delay in [225 * 2, 556 * 2] {
        var buffer = [Double](repeating: 0, count: delay)
        var position = 0
        for i in 0..<out.count {
            let y = buffer[position]
            let x = out[i]
            buffer[position] = x + y * 0.5
            out[i] = y - x * 0.5
            position = (position + 1) % delay
        }
    }
    return zip(input, out).map { $0 + $1 * mix }
}

let wetPluck = reverb(pluck, mix: 0.35)
let wetPad = reverb(pad, mix: 0.25)

var left = [Float](repeating: 0, count: count)
var right = [Float](repeating: 0, count: count)
var peak = 0.0
var mixed = [Double](repeating: 0, count: count)
for i in 0..<count {
    let t = Double(i) / sampleRate
    let d = duck(t)
    var s = wetPad[i] * d + wetPluck[i] + drums[i] + bass[i] * d + fx[i]
    // Fade akhir.
    if t > duration - 1.5 { s *= max(0, (duration - t) / 1.5) }
    s = tanh(s * 1.3)
    mixed[i] = s
    peak = max(peak, abs(s))
}
let gain = 0.89 / peak
// Sedikit lebar stereo: pluck agak ke kanan, pad delay 12 ms di kiri.
let haas = Int(0.012 * sampleRate)
for i in 0..<count {
    let base = mixed[i] * gain
    let widen = (i >= haas ? wetPad[i - haas] - wetPad[i] : 0) * 0.15 * gain
    left[i] = Float(base + widen)
    right[i] = Float(base - widen)
}

// MARK: WAV 16-bit stereo.
var data = Data()
func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
let byteCount = count * 4
data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + byteCount))
data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(2))
append(UInt32(sampleRate)); append(UInt32(sampleRate * 4)); append(UInt16(4)); append(UInt16(16))
data.append(contentsOf: Array("data".utf8)); append(UInt32(byteCount))
for i in 0..<count {
    append(Int16(max(-1, min(1, left[i])) * 32767))
    append(Int16(max(-1, min(1, right[i])) * 32767))
}
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Fonibar-music.wav"
try data.write(to: URL(fileURLWithPath: output))
print("OK \(output) peak \(peak)")

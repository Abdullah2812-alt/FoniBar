//
//  MediaAnimation.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

nonisolated enum MediaAnimationStyle: String, CaseIterable, Identifiable, Sendable {
    case bars, wave, cat, chick, dots, vinyl

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bars: "Equalizer"
        case .wave: "Gelombang"
        case .cat: "Kucing"
        case .chick: "Anak ayam"
        case .dots: "Titik"
        case .vinyl: "Piringan hitam"
        }
    }

    /// Perbandingan lebar : tinggi gambar.
    var aspect: CGFloat {
        switch self {
        case .bars: 1.3
        case .wave: 2.4
        case .cat, .chick: 1.6
        case .dots: 1.8
        case .vinyl: 1
        }
    }
}

/// Animasi media sesuai gaya pilihan. Tanpa `style`, memakai pilihan di Pengaturan.
struct MediaAnimationView: View {
    var style: MediaAnimationStyle?
    var isPlaying: Bool
    var tint: Color
    var height: CGFloat = 14
    /// Untuk preview dan snapshot: gambar satu frame pada waktu tertentu, tanpa animasi.
    var fixedTime: Double?

    @AppStorage(Preferences.nowPlayingAnimationKey) private var saved = MediaAnimationStyle.bars
    @AppStorage(Preferences.nowPlayingColorKey) private var colorSetting = MediaColor.automatic
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var current: MediaAnimationStyle { style ?? saved }
    /// Pose diam yang tetap terlihat "bermain" (bukan pose jeda).
    static let stillTime = 0.35
    /// Warna pilihan di Pengaturan menang; "Otomatis" memakai warna sumber (Music, Spotify, YouTube).
    private var color: Color { MediaColor.color(from: colorSetting) ?? tint }

    var body: some View {
        let tint = color
        return Group {
            if current == .bars {
                // Batang equalizer yang terlalu tinggi terlihat berat; batasi.
                EqualizerView(isPlaying: isPlaying, tint: tint, bars: height < 13 ? 3 : 4, height: min(height, 16))
            } else if let still = fixedTime ?? (reduceMotion ? MediaAnimationView.stillTime : nil) {
                // Kurangi gerakan: animasi berulang diganti satu pose diam.
                Canvas { graphics, size in
                    MediaPainter(context: graphics, size: size, time: still, playing: isPlaying, tint: tint).draw(current)
                }
                .frame(width: height * current.aspect, height: height)
            } else {
                // Saat dijeda timeline berhenti; gambar memakai pose diam (kucing tidur, dsb).
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isPlaying)) { context in
                    let time = context.date.timeIntervalSinceReferenceDate
                    Canvas { graphics, size in
                        let painter = MediaPainter(context: graphics, size: size, time: time, playing: isPlaying, tint: tint)
                        painter.draw(current)
                    }
                }
                .frame(width: height * current.aspect, height: height)
            }
        }
        .accessibilityLabel(isPlaying ? "Sedang diputar" : "Dijeda")
    }
}

/// Semua gambar memakai satuan `u` = tinggi / 20, jadi skalanya ikut ukuran.
private struct MediaPainter {
    let context: GraphicsContext
    let size: CGSize
    let time: Double
    let playing: Bool
    let tint: Color

    private var u: CGFloat { size.height / 20 }
    /// Sekitar 120 BPM: dua ketukan per detik.
    private var beat: Double { time * .pi * 2 }

    func draw(_ style: MediaAnimationStyle) {
        switch style {
        case .bars: break
        case .wave: wave()
        case .cat: cat()
        case .chick: chick()
        case .dots: dots()
        case .vinyl: vinyl()
        }
    }

    // MARK: Gelombang

    private func wave() {
        let mid = size.height / 2
        let amplitude = playing ? size.height * 0.4 : size.height * 0.04
        for layer in 0..<2 {
            var path = Path()
            for step in 0...Int(size.width) {
                let x = CGFloat(step)
                let progress = x / size.width
                // Ujung gelombang mengecil supaya tidak terpotong kasar.
                let envelope = sin(progress * .pi)
                let phase = Double(progress) * .pi * 2 * 1.6 - time * 5 + Double(layer) * 1.4
                let y = mid + amplitude * envelope * CGFloat(sin(phase)) * (layer == 0 ? 1 : 0.6)
                step == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
            }
            context.stroke(path, with: .color(layer == 0 ? tint : tint.opacity(0.45)),
                           style: StrokeStyle(lineWidth: (layer == 0 ? 1.8 : 1.2) * max(1, u), lineCap: .round))
        }
    }

    // MARK: Kucing dengan headphone

    private func cat() {
        let bob = playing ? -abs(sin(beat)) * 2.2 * u : 0
        let tilt = playing ? sin(beat / 2) * 0.22 : 0.12

        var head = context
        head.translateBy(x: size.width * 0.38, y: size.height * 0.6 + bob)
        head.rotate(by: .radians(tilt))

        let fur = Color(white: 0.93)
        // Telinga, satu berkedut sesekali.
        let twitch = playing && sin(time * 1.3) > 0.93 ? 1.2 * u : 0
        head.fill(triangle(CGPoint(x: -6.8 * u, y: -2 * u), CGPoint(x: -5.4 * u, y: -9.5 * u + twitch), CGPoint(x: -1.6 * u, y: -5.2 * u)), with: .color(fur))
        head.fill(triangle(CGPoint(x: 6.8 * u, y: -2 * u), CGPoint(x: 5.4 * u, y: -9.5 * u), CGPoint(x: 1.6 * u, y: -5.2 * u)), with: .color(fur))
        head.fill(Path(ellipseIn: CGRect(x: -7.5 * u, y: -6.5 * u, width: 15 * u, height: 12.5 * u)), with: .color(fur))

        // Headphone.
        var band = Path()
        band.move(to: CGPoint(x: -7.8 * u, y: -0.5 * u))
        band.addQuadCurve(to: CGPoint(x: 7.8 * u, y: -0.5 * u), control: CGPoint(x: 0, y: -15.5 * u))
        head.stroke(band, with: .color(tint), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
        for x in [-9.4 * u, 6.2 * u] {
            head.fill(Path(roundedRect: CGRect(x: x, y: -3 * u, width: 3.2 * u, height: 5.6 * u), cornerRadius: 1.4 * u), with: .color(tint))
        }

        // Mata: "^ ^" menikmati lagu, atau garis lengkung ke bawah saat tidur.
        let eye = Color(white: 0.15)
        for x in [-3 * u, 3 * u] {
            var path = Path()
            path.move(to: CGPoint(x: x - 1.3 * u, y: 0.4 * u))
            path.addQuadCurve(to: CGPoint(x: x + 1.3 * u, y: 0.4 * u),
                              control: CGPoint(x: x, y: playing ? -1.9 * u : 1.9 * u))
            head.stroke(path, with: .color(eye), style: StrokeStyle(lineWidth: 0.9 * u, lineCap: .round))
        }
        head.fill(Path(ellipseIn: CGRect(x: -0.9 * u, y: 1.9 * u, width: 1.8 * u, height: 1.2 * u)), with: .color(.pink))

        playing ? notes() : sleeping()
    }

    // MARK: Anak ayam melompat

    private func chick() {
        let hop = playing ? abs(sin(beat * 1.1)) : 0
        // Gepeng saat mendarat, memanjang saat di udara.
        let landing = playing ? max(0, 1 - hop * 4) : 0
        let scaleX = 1 + 0.12 * landing
        let scaleY = 1 - 0.12 * landing + 0.05 * hop

        let ground = size.height * 0.92
        let orange = Color(red: 1, green: 0.55, blue: 0.1)
        // Kaki tetap di tanah.
        for x in [size.width * 0.34, size.width * 0.44] {
            var leg = Path()
            leg.move(to: CGPoint(x: x, y: ground - 2.2 * u - hop * 3.5 * u))
            leg.addLine(to: CGPoint(x: x, y: ground - hop * 3.5 * u))
            context.stroke(leg, with: .color(orange), style: StrokeStyle(lineWidth: 0.9 * u, lineCap: .round))
        }

        var body = context
        body.translateBy(x: size.width * 0.39, y: ground - 8.5 * u - hop * 3.5 * u)
        body.scaleBy(x: scaleX, y: scaleY)

        let yellow = Color(red: 1, green: 0.84, blue: 0.24)
        body.fill(Path(ellipseIn: CGRect(x: -6.5 * u, y: -6.5 * u, width: 13 * u, height: 12.5 * u)), with: .color(yellow))

        // Jambul.
        var tuft = Path()
        tuft.move(to: CGPoint(x: -0.5 * u, y: -6.2 * u))
        tuft.addQuadCurve(to: CGPoint(x: 1.5 * u, y: -9 * u), control: CGPoint(x: -1.5 * u, y: -9 * u))
        body.stroke(tuft, with: .color(yellow), style: StrokeStyle(lineWidth: 1.2 * u, lineCap: .round))

        // Sayap mengepak.
        var wing = body
        wing.translateBy(x: 2.8 * u, y: 1 * u)
        wing.rotate(by: .radians(playing ? -0.7 * abs(sin(beat * 2.2)) : 0))
        wing.fill(Path(ellipseIn: CGRect(x: -0.5 * u, y: -1.6 * u, width: 5 * u, height: 3.2 * u)),
                  with: .color(Color(red: 0.96, green: 0.72, blue: 0.12)))

        // Paruh dan mata.
        body.fill(triangle(CGPoint(x: -6 * u, y: -1.6 * u), CGPoint(x: -9 * u, y: -0.4 * u), CGPoint(x: -6 * u, y: 0.8 * u)), with: .color(orange))
        if playing {
            var eye = Path()
            eye.move(to: CGPoint(x: -3.8 * u, y: -2.2 * u))
            eye.addQuadCurve(to: CGPoint(x: -1.4 * u, y: -2.2 * u), control: CGPoint(x: -2.6 * u, y: -4.2 * u))
            body.stroke(eye, with: .color(Color(white: 0.15)), style: StrokeStyle(lineWidth: 0.9 * u, lineCap: .round))
        } else {
            body.fill(Path(ellipseIn: CGRect(x: -3.4 * u, y: -3.4 * u, width: 1.8 * u, height: 1.8 * u)), with: .color(Color(white: 0.15)))
        }

        if playing { notes() }
    }

    // MARK: Titik

    private func dots() {
        let radius = size.height * 0.17
        let spacing = size.width / 3
        for index in 0..<3 {
            let pulse = playing ? abs(sin(time * 4 + Double(index) * 0.7)) : 0
            let scale = 0.6 + 0.4 * pulse
            let r = radius * scale
            let center = CGPoint(x: spacing * (CGFloat(index) + 0.5), y: size.height / 2 - CGFloat(pulse) * size.height * 0.15)
            context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                         with: .color(tint.opacity(0.5 + 0.5 * pulse)))
        }
    }

    // MARK: Piringan hitam

    private func vinyl() {
        let radius = size.height / 2 * 0.96
        var disc = context
        disc.translateBy(x: size.width / 2, y: size.height / 2)
        disc.fill(Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)), with: .color(Color(white: 0.16)))
        for groove in [0.82, 0.66] {
            let r = radius * groove
            disc.stroke(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)),
                        with: .color(.white.opacity(0.12)), lineWidth: max(0.5, 0.4 * u))
        }
        // Kilau yang berputar membuat rotasinya terlihat (piringan polos tidak kelihatan berputar).
        disc.rotate(by: .radians(time * .pi * 2 * 0.55))
        var glint = Path()
        glint.move(to: CGPoint(x: radius * 0.45, y: 0))
        glint.addLine(to: CGPoint(x: radius * 0.9, y: 0))
        glint.move(to: CGPoint(x: -radius * 0.45, y: 0))
        glint.addLine(to: CGPoint(x: -radius * 0.9, y: 0))
        disc.stroke(glint, with: .color(.white.opacity(0.32)), style: StrokeStyle(lineWidth: max(0.8, 0.8 * u), lineCap: .round))
        let label = radius * 0.38
        disc.fill(Path(ellipseIn: CGRect(x: -label, y: -label, width: label * 2, height: label * 2)), with: .color(tint))
        disc.fill(Path(CGRect(x: -label * 0.15, y: -label, width: label * 0.3, height: label * 0.5)), with: .color(.white.opacity(0.35)))
        let hole = radius * 0.07
        disc.fill(Path(ellipseIn: CGRect(x: -hole, y: -hole, width: hole * 2, height: hole * 2)), with: .color(.black))
    }

    // MARK: Hiasan

    /// Dua not balok naik dan memudar di sisi kanan.
    private func notes() {
        for (index, symbol) in ["♪", "♫"].enumerated() {
            let progress = (time * 0.7 + Double(index) * 0.5).truncatingRemainder(dividingBy: 1)
            var note = context
            note.opacity = sin(progress * .pi)
            let x = size.width * (0.78 + 0.1 * CGFloat(index)) + CGFloat(sin(progress * .pi * 2)) * u
            let y = size.height * 0.8 - CGFloat(progress) * size.height * 0.75
            note.draw(Text(symbol).font(.system(size: 7 * u, weight: .bold)).foregroundStyle(tint), at: CGPoint(x: x, y: y))
        }
    }

    private func sleeping() {
        context.draw(Text("z").font(.system(size: 6 * u, weight: .bold)).foregroundStyle(.white.opacity(0.6)),
                     at: CGPoint(x: size.width * 0.8, y: size.height * 0.4))
        context.draw(Text("z").font(.system(size: 4.5 * u, weight: .bold)).foregroundStyle(.white.opacity(0.4)),
                     at: CGPoint(x: size.width * 0.92, y: size.height * 0.18))
    }

    private func triangle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Path {
        var path = Path()
        path.move(to: a)
        path.addLine(to: b)
        path.addLine(to: c)
        path.closeSubpath()
        return path
    }
}

/// Sengaja `Grid`, bukan `LazyVGrid`: di dalam `Form` macOS grid lazy bisa tidak menggambar
/// ulang saat pilihan berubah, sehingga sorotan tertinggal di kotak lama.
struct MediaAnimationPicker: View {
    private let columns = 3

    private var rows: [[MediaAnimationStyle]] {
        let all = MediaAnimationStyle.allCases
        return stride(from: 0, to: all.count, by: columns).map { Array(all[$0..<min($0 + columns, all.count)]) }
    }

    var body: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 12) {
            ForEach(rows, id: \.first) { row in
                GridRow {
                    ForEach(row) { style in
                        StyleTile(style: style)
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }
}

/// Tiap kotak membaca pilihan langsung dari UserDefaults, jadi sorotannya ikut
/// berubah walau sel Form induknya tidak digambar ulang.
private struct StyleTile: View {
    let style: MediaAnimationStyle
    @AppStorage(Preferences.nowPlayingAnimationKey) private var selection = MediaAnimationStyle.bars

    private var isSelected: Bool { selection == style }

    var body: some View {
        Button {
            selection = style
        } label: {
            VStack(spacing: 6) {
                MediaAnimationView(style: style, isPlaying: true, tint: .orange, height: 22)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(.black, in: RoundedRectangle(cornerRadius: 10))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 2)
                    }
                Text(style.title)
                    .font(.caption)
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Warna

/// Warna animasi: "auto" atau hex "#RRGGBB", disimpan di UserDefaults.
nonisolated enum MediaColor {
    static let automatic = "auto"

    static let presets: [(name: String, hex: String)] = [
        ("Oranye", "#FF9500"), ("Pink", "#FF2D55"), ("Merah", "#FF3B30"), ("Kuning", "#FFD60A"),
        ("Hijau", "#34C759"), ("Biru", "#0A84FF"), ("Ungu", "#BF5AF2"), ("Putih", "#FFFFFF"),
    ]

    /// nil berarti otomatis (atau nilai rusak): pakai warna sumber.
    static func color(from setting: String) -> Color? {
        guard let rgb = ClipClassifier.hexColor(setting) else { return nil }
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    static func hex(from color: Color) -> String? {
        guard let srgb = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        func byte(_ value: CGFloat) -> Int { Int((min(max(value, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(srgb.redComponent), byte(srgb.greenComponent), byte(srgb.blueComponent))
    }

    static func isPreset(_ setting: String) -> Bool {
        presets.contains { $0.hex.caseInsensitiveCompare(setting) == .orderedSame }
    }
}

struct MediaColorPicker: View {
    @AppStorage(Preferences.nowPlayingColorKey) private var setting = MediaColor.automatic

    var body: some View {
        HStack(spacing: 8) {
            ColorSwatch(value: MediaColor.automatic, name: String(localized: "Otomatis (warna sumber)"))
            ForEach(MediaColor.presets, id: \.hex) { preset in
                ColorSwatch(value: preset.hex, name: preset.name)
            }
            Spacer(minLength: 0)
            ColorPicker("Warna lain", selection: Binding(
                get: { MediaColor.color(from: setting) ?? .orange },
                set: { if let hex = MediaColor.hex(from: $0) { setting = hex } }
            ), supportsOpacity: false)
            .labelsHidden()
            .overlay {
                // Penanda saat warna bebas (bukan preset) sedang dipakai.
                if setting != MediaColor.automatic && !MediaColor.isPreset(setting) {
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.accentColor, lineWidth: 2)
                        .padding(-3)
                        .allowsHitTesting(false)
                }
            }
            .help("Pilih warna lain")
        }
        .padding(.vertical, 2)
    }
}

/// Tiap swatch membaca pilihan sendiri (pelajaran dari pemilih animasi: sel Form
/// induk belum tentu digambar ulang).
private struct ColorSwatch: View {
    let value: String
    let name: String
    @AppStorage(Preferences.nowPlayingColorKey) private var setting = MediaColor.automatic

    private var isSelected: Bool { setting.caseInsensitiveCompare(value) == .orderedSame }

    var body: some View {
        Button {
            setting = value
        } label: {
            Group {
                if let color = MediaColor.color(from: value) {
                    Circle().fill(color)
                } else {
                    // Otomatis: campuran warna Music, Spotify, dan YouTube.
                    Circle().fill(AngularGradient(colors: [
                        Color(red: 0.98, green: 0.24, blue: 0.36),
                        Color(red: 0.12, green: 0.84, blue: 0.38),
                        Color(red: 1, green: 0.2, blue: 0.2),
                        Color(red: 0.98, green: 0.24, blue: 0.36),
                    ], center: .center))
                }
            }
            .frame(width: 20, height: 20)
            .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1))
            .padding(3)
            .overlay(Circle().strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

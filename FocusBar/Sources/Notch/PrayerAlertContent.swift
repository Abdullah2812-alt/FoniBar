//
//  PrayerAlertContent.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct PrayerAlert: Equatable {
    let time: PrayerTime
    /// false = pengingat beberapa menit sebelumnya.
    let arrived: Bool
    /// Sesi fokus dijeda otomatis saat waktu masuk.
    var pausedFocus = false
}

nonisolated enum PrayerAlertStyle: String, CaseIterable, Identifiable, Sendable {
    case sky, timeline, countdown, calligraphy, classic

    var id: Self { self }

    var title: String {
        switch self {
        case .sky: "Langit"
        case .timeline: String(localized: "Garis waktu")
        case .countdown: "Hitung mundur"
        case .calligraphy: "Kaligrafi"
        case .classic: "Klasik"
        }
    }

}

extension PrayerName {
    var arabic: String {
        switch self {
        case .fajr: "الفجر"
        case .sunrise: "الشروق"
        case .dhuhr: "الظهر"
        case .asr: "العصر"
        case .maghrib: "المغرب"
        case .isha: "العشاء"
        }
    }

    /// Posisi matahari di busur langit (0 = terbit, 1 = terbenam), atau nil saat malam.
    var sunArc: Double? {
        switch self {
        case .fajr, .isha: nil
        case .sunrise: 0.02
        case .dhuhr: 0.5
        case .asr: 0.74
        case .maghrib: 0.93
        }
    }
}

enum PrayerTheme {
    static let tint = Color(red: 0.36, green: 0.78, blue: 0.62)

    static func sky(_ name: PrayerName) -> [Color] {
        switch name {
        case .fajr: [rgb(0x1B2A4E), rgb(0x4D3F7A), rgb(0xD98B78)]
        case .sunrise: [rgb(0x3A6EA5), rgb(0xF2B880)]
        case .dhuhr: [rgb(0x1F6FD1), rgb(0x6DBDF5)]
        case .asr: [rgb(0x2D6CB8), rgb(0xE9B65E)]
        case .maghrib: [rgb(0x34265C), rgb(0xB64E6A), rgb(0xF0924E)]
        case .isha: [rgb(0x070B1F), rgb(0x18234D)]
        }
    }

    private static func rgb(_ hex: Int) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

struct PrayerAlertContent: View {
    let model: NotchModel
    let alert: PrayerAlert
    /// Untuk pratinjau; nil = pakai pilihan di Pengaturan.
    var style: PrayerAlertStyle?
    @AppStorage(Preferences.prayerAlertStyleKey) private var storedStyle = PrayerAlertStyle.sky.rawValue

    var body: some View {
        // Hitung mundur per detik hanya untuk gaya yang menampilkannya.
        let selected = style ?? PrayerAlertStyle(rawValue: storedStyle) ?? .sky
        TimelineView(.periodic(from: .now, by: selected == .countdown ? 1 : 15)) { context in
            let info = PrayerAlertInfo(alert: alert, now: context.date)
            switch selected {
            case .sky: SkyPrayerAlert(model: model, info: info)
            case .timeline: TimelinePrayerAlert(model: model, info: info)
            case .countdown: CountdownPrayerAlert(model: model, info: info)
            case .calligraphy: CalligraphyPrayerAlert(model: model, info: info)
            case .classic: ClassicPrayerAlert(model: model, info: info)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Bagian bersama

struct PrayerAlertInfo {
    let alert: PrayerAlert
    let now: Date

    var name: PrayerName { alert.time.name }
    var clock: String { alert.time.date.formatted(date: .omitted, time: .shortened) }
    var secondsLeft: TimeInterval { max(0, alert.time.date.timeIntervalSince(now)) }
    var minutesLeft: Int { max(1, Int((secondsLeft / 60).rounded(.up))) }

    /// "09:41"
    var countdown: String {
        let seconds = Int(secondsLeft.rounded(.up))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    /// "10 menit lagi" atau "Masuk 15.12".
    var timing: String {
        alert.arrived ? String(localized: "Masuk \(clock)") : String(localized: "\(minutesLeft) menit lagi")
    }

    var headline: String { alert.arrived ? String(localized: "Waktu shalat") : String(localized: "Shalat sebentar lagi") }

    /// Panjang jendela pengingat, untuk progres hitung mundur.
    var leadWindow: TimeInterval { TimeInterval(max(Preferences.prayerReminderMinutes, 10) * 60) }

    /// Jadwal hari ini; dihitung ulang bila layanan belum aktif (misalnya saat pratinjau).
    @MainActor var schedule: [PrayerTime] {
        let service = AppServices.shared.prayer
        if !service.today.isEmpty { return service.today }
        let location = service.location ?? .preview
        return PrayerCalculator.times(on: now, location: location, method: Preferences.prayerMethod)
    }
}

private struct PrayerAlertHeader: View {
    let model: NotchModel
    let title: String
    var tint: Color = PrayerTheme.tint

    var body: some View {
        HStack {
            Label(title, systemImage: "moon.stars.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            Spacer(minLength: model.notchSize.width + 24)
            Text(AppServices.shared.prayer.location?.name ?? "")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 22)
        .frame(height: model.notchSize.height)
    }
}

private struct PrayerAlertActions: View {
    let alert: PrayerAlert
    var fill: Color = PrayerTheme.tint
    var label: Color = .black
    var secondary: Color = .white.opacity(0.12)
    /// Tanpa tombol "Tutup" (tempat sempit); notch tetap tertutup sendiri atau dengan Esc.
    var compact = false
    @Environment(FocusTimer.self) private var timer

    private var services: AppServices { .shared }

    var body: some View {
        HStack(spacing: 8) {
            if alert.arrived {
                button(String(localized: "Sudah shalat"), systemImage: "checkmark", prominent: true) {
                    services.prayer.markPrayed(alert.time)
                    services.notch.dismissAlert()
                }
                if timer.state == .paused {
                    button(String(localized: "Lanjutkan fokus"), systemImage: "play.fill", prominent: false) {
                        timer.toggle()
                        services.notch.dismissAlert()
                    }
                }
            } else if timer.state == .running {
                button(String(localized: "Jeda fokus"), systemImage: "pause.fill", prominent: true) {
                    timer.pause()
                    services.notch.dismissAlert()
                }
            }
            if !compact {
                button(String(localized: "Tutup"), systemImage: nil, prominent: false) {
                    services.notch.dismissAlert()
                }
            }
        }
    }

    private func button(_ title: String, systemImage: String?, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.callout.weight(prominent ? .semibold : .regular))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(prominent ? AnyShapeStyle(fill) : AnyShapeStyle(secondary), in: Capsule())
            .foregroundStyle(prominent ? label : .white)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Langit

/// Kartu bergradasi warna langit, dengan matahari/bulan di busurnya.
private struct SkyPrayerAlert: View {
    let model: NotchModel
    let info: PrayerAlertInfo

    var body: some View {
        VStack(spacing: 0) {
            PrayerAlertHeader(model: model, title: info.headline)
            ZStack(alignment: .leading) {
                LinearGradient(colors: PrayerTheme.sky(info.name), startPoint: .top, endPoint: .bottom)
                if info.name.sunArc == nil { StarField() }
                SunArc(position: info.name.sunArc)
                    .frame(width: 210)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, 12)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(info.alert.arrived ? "SUDAH MASUK" : "SEBENTAR LAGI")
                        .font(.caption2.weight(.bold))
                        .tracking(1.2)
                        .opacity(0.75)
                    Text(info.name.title)
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Text("\(info.clock) · \(info.alert.arrived ? (info.alert.pausedFocus ? "fokus dijeda" : "sekarang") : info.timing)")
                        .font(.callout.weight(.medium))
                        .monospacedDigit()
                        .opacity(0.9)
                    PrayerAlertActions(alert: info.alert, fill: .white, label: .black.opacity(0.85), secondary: .black.opacity(0.25))
                        .padding(.top, 8)
                }
                .padding(.horizontal, 18)
            }
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
        }
    }
}

/// Bintang statis untuk Subuh dan Isya (posisi tetap, tidak berkedip).
struct StarField: View {
    var body: some View {
        Canvas { context, size in
            var generator = SeededGenerator(seed: 7)
            for _ in 0..<40 {
                let point = CGPoint(x: .random(in: 0...size.width, using: &generator),
                                    y: .random(in: 0...size.height * 0.8, using: &generator))
                let radius = CGFloat.random(in: 0.5...1.4, using: &generator)
                context.fill(Path(ellipseIn: CGRect(x: point.x, y: point.y, width: radius * 2, height: radius * 2)),
                             with: .color(.white.opacity(.random(in: 0.3...0.9, using: &generator))))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

/// Busur lintasan matahari; nil = malam (bulan di tengah langit).
private struct SunArc: View {
    let position: Double?

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let base = proxy.size.height - 26
            let radius = width / 2 - 14
            let center = CGPoint(x: width / 2, y: base)
            let point: CGPoint = {
                guard let position else { return CGPoint(x: center.x + radius * 0.35, y: base - radius * 0.7) }
                let angle = Double.pi * (1 - position)
                return CGPoint(x: center.x + radius * cos(angle), y: base - radius * 0.78 * sin(angle))
            }()

            ZStack {
                Path { path in
                    for step in 0...48 {
                        let angle = Double.pi * (1 - Double(step) / 48)
                        let arcPoint = CGPoint(x: center.x + radius * cos(angle), y: base - radius * 0.78 * sin(angle))
                        if step == 0 { path.move(to: arcPoint) } else { path.addLine(to: arcPoint) }
                    }
                }
                .stroke(.white.opacity(0.35), style: StrokeStyle(lineWidth: 1.2, dash: [3, 4]))

                Rectangle()
                    .fill(.white.opacity(0.3))
                    .frame(width: width - 8, height: 1)
                    .position(x: width / 2, y: base)

                Circle()
                    .fill(.white.opacity(position == nil ? 0.12 : 0.35))
                    .frame(width: 46, height: 46)
                    .blur(radius: 10)
                    .position(point)
                Image(systemName: position == nil ? "moon.fill" : "sun.max.fill")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundStyle(position == nil ? Color.white : Color(red: 1, green: 0.88, blue: 0.5))
                    .position(point)
            }
        }
    }
}

// MARK: - Garis waktu

/// Nama shalat besar, lalu jadwal sehari dengan titik posisi sekarang.
private struct TimelinePrayerAlert: View {
    let model: NotchModel
    let info: PrayerAlertInfo

    var body: some View {
        VStack(spacing: 0) {
            PrayerAlertHeader(model: model, title: info.headline)
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(info.name.title)
                                .font(.title2.weight(.bold))
                            Text(info.clock)
                                .font(.title3.weight(.medium))
                                .monospacedDigit()
                                .foregroundStyle(PrayerTheme.tint)
                        }
                        Text(info.alert.pausedFocus ? String(localized: "\(info.timing) · fokus dijeda") : info.timing)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .layoutPriority(-1)
                    Spacer(minLength: 0)
                    PrayerAlertActions(alert: info.alert, compact: info.alert.arrived)
                        .fixedSize()
                }
                PrayerTimelineTrack(schedule: info.schedule, target: info.name, now: info.now)
                    .frame(height: 46)
            }
            .padding(.horizontal, 26)
            .frame(maxHeight: .infinity)
            .padding(.bottom, 10)
        }
    }
}

private struct PrayerTimelineTrack: View {
    let schedule: [PrayerTime]
    let target: PrayerName
    let now: Date

    /// Titik berjarak sama; progres bergerak di antara dua waktu.
    private var progress: Double {
        guard schedule.count > 1 else { return 0 }
        guard let index = schedule.lastIndex(where: { $0.date <= now }) else { return 0 }
        guard index < schedule.count - 1 else { return 1 }
        let span = schedule[index + 1].date.timeIntervalSince(schedule[index].date)
        let fraction = span > 0 ? now.timeIntervalSince(schedule[index].date) / span : 0
        return (Double(index) + fraction) / Double(schedule.count - 1)
    }

    var body: some View {
        GeometryReader { proxy in
            let inset: CGFloat = 22
            let width = proxy.size.width - inset * 2
            let step = schedule.count > 1 ? width / CGFloat(schedule.count - 1) : 0
            ZStack(alignment: .topLeading) {
                Capsule().fill(.white.opacity(0.12))
                    .frame(width: width, height: 3)
                    .offset(x: inset, y: 5)
                Capsule().fill(PrayerTheme.tint.opacity(0.7))
                    .frame(width: width * progress, height: 3)
                    .offset(x: inset, y: 5)

                ForEach(Array(schedule.enumerated()), id: \.offset) { index, time in
                    let x = inset + step * CGFloat(index)
                    let isTarget = time.name == target
                    let passed = time.date <= now
                    Circle()
                        .fill(isTarget ? PrayerTheme.tint : (passed ? PrayerTheme.tint.opacity(0.7) : Color.white.opacity(0.25)))
                        .frame(width: isTarget ? 13 : 7, height: isTarget ? 13 : 7)
                        .background {
                            if isTarget {
                                Circle().fill(PrayerTheme.tint.opacity(0.3)).frame(width: 24, height: 24)
                            }
                        }
                        .position(x: x, y: 6.5)
                    VStack(spacing: 1) {
                        Text(time.name.title)
                            .font(.caption2.weight(isTarget ? .bold : .regular))
                        Text(time.date, format: .dateTime.hour().minute())
                            .font(.caption2)
                            .monospacedDigit()
                    }
                    .foregroundStyle(isTarget ? AnyShapeStyle(PrayerTheme.tint) : AnyShapeStyle(.secondary))
                    .fixedSize()
                    .position(x: x, y: 32)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Hitung mundur

/// Cincin progres dengan menit:detik di tengahnya.
private struct CountdownPrayerAlert: View {
    let model: NotchModel
    let info: PrayerAlertInfo

    private var progress: Double {
        info.alert.arrived ? 1 : min(1, max(0, 1 - info.secondsLeft / info.leadWindow))
    }

    var body: some View {
        VStack(spacing: 0) {
            PrayerAlertHeader(model: model, title: info.headline)
            HStack(spacing: 22) {
                ZStack {
                    Circle().stroke(.white.opacity(0.1), lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(PrayerTheme.tint, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        if info.alert.arrived {
                            Image(systemName: info.name.symbol)
                                .font(.system(size: 26, weight: .medium))
                                .foregroundStyle(PrayerTheme.tint)
                        } else {
                            Text(info.countdown)
                                .font(.system(size: 22, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                            Text("lagi")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(width: 96, height: 96)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(info.alert.arrived ? "Waktu \(info.name.title)" : info.name.title)
                        .font(.title2.weight(.bold))
                    Text(info.alert.pausedFocus ? "\(info.clock) · sesi fokus dijeda" : "Masuk pukul \(info.clock)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    PrayerAlertActions(alert: info.alert)
                        .padding(.top, 8)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 30)
            .frame(maxHeight: .infinity)
            .padding(.bottom, 12)
        }
    }
}

// MARK: - Kaligrafi

/// Nama shalat dalam huruf Arab di tengah, dengan ornamen garis.
private struct CalligraphyPrayerAlert: View {
    let model: NotchModel
    let info: PrayerAlertInfo

    var body: some View {
        VStack(spacing: 0) {
            PrayerAlertHeader(model: model, title: info.headline)
            VStack(spacing: 4) {
                HStack(spacing: 14) {
                    Ornament()
                    Text(info.name.arabic)
                        .font(.system(size: 36, weight: .regular, design: .serif))
                        .foregroundStyle(PrayerTheme.tint)
                        .accessibilityHidden(true)
                    Ornament().scaleEffect(x: -1)
                }
                Text("\(info.name.title) · \(info.clock) · \(info.alert.pausedFocus ? "fokus dijeda" : info.timing)")
                    .font(.callout)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                PrayerAlertActions(alert: info.alert)
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 14)
        }
    }
}

private struct Ornament: View {
    var body: some View {
        HStack(spacing: 6) {
            LinearGradient(colors: [.clear, PrayerTheme.tint.opacity(0.7)], startPoint: .leading, endPoint: .trailing)
                .frame(width: 70, height: 1)
            Rectangle()
                .fill(PrayerTheme.tint)
                .frame(width: 5, height: 5)
                .rotationEffect(.degrees(45))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Klasik

/// Tampilan pertama: ikon besar di kiri, teks dan tombol di kanan.
private struct ClassicPrayerAlert: View {
    let model: NotchModel
    let info: PrayerAlertInfo

    var body: some View {
        VStack(spacing: 0) {
            PrayerAlertHeader(model: model, title: info.headline)
            HStack(alignment: .center, spacing: 16) {
                Image(systemName: info.name.symbol)
                    .font(.system(size: 34, weight: .medium))
                    .foregroundStyle(PrayerTheme.tint)
                    .frame(width: 56)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(info.alert.arrived ? "Waktu \(info.name.title)" : "\(info.name.title) \(info.clock)")
                        .font(.title3.weight(.semibold))
                    Text(info.alert.arrived ? (info.alert.pausedFocus ? String(localized: "\(info.clock) · sesi fokus dijeda") : String(localized: "Masuk pukul \(info.clock)")) : info.timing)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    PrayerAlertActions(alert: info.alert)
                        .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 26)
            .frame(maxHeight: .infinity)
            .padding(.bottom, 12)
        }
    }
}

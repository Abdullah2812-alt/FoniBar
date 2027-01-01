//
//  SmartCard.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftData
import SwiftUI

/// Kartu besar di kiri notch yang terbuka; isinya mengikuti situasi.
nonisolated enum SmartCardKind: Equatable, Sendable {
    case timer, prayer, meeting, build, media, summary
}

nonisolated enum SmartCardChooser {
    /// Meeting tampil mulai 15 menit sebelum dimulai sampai selesai.
    static let meetingLead: TimeInterval = 15 * 60
    /// Build yang baru selesai tampil 10 menit; build gagal 30 menit.
    static let buildRecent: TimeInterval = 10 * 60
    static let failedBuildRecent: TimeInterval = 30 * 60

    static func choose(
        timerActive: Bool,
        meeting: (start: Date, end: Date)?,
        lastBuild: (end: Date, failed: Bool)?,
        hasMedia: Bool,
        prayerDue: Bool = false,
        now: Date = .now
    ) -> SmartCardKind {
        // Sesi fokus yang berjalan selalu menang: itu yang sedang dikerjakan.
        if timerActive { return .timer }
        // Menjelang dan awal waktu shalat (rentangnya dihitung PrayerService).
        if prayerDue { return .prayer }
        if let meeting, meeting.end > now, meeting.start.timeIntervalSince(now) <= meetingLead {
            return .meeting
        }
        if let lastBuild {
            let age = now.timeIntervalSince(lastBuild.end)
            if age >= 0, age <= (lastBuild.failed ? failedBuildRecent : buildRecent) { return .build }
        }
        if hasMedia { return .media }
        return .summary
    }
}

extension SmartCardChooser {
    @MainActor static func current(pinnedTimer: Bool) -> SmartCardKind {
        if pinnedTimer { return .timer }
        let services = AppServices.shared
        return choose(
            timerActive: services.timer.state != .idle,
            meeting: services.calendar.highlighted.map { ($0.start, $0.end) },
            lastBuild: services.builds.lastBuild.map { ($0.end, $0.status == .failed) },
            hasMedia: services.nowPlaying.current != nil,
            prayerDue: services.prayer.cardPrayer != nil
        )
    }
}

// MARK: - Tampilan

struct SmartCardView: View {
    let kind: SmartCardKind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch kind {
            case .timer: TimerCard()
            case .prayer: PrayerCard()
            case .meeting: MeetingCard()
            case .build: BuildCard()
            case .media: MediaCard()
            case .summary: SummaryCard()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(10)
        .background { cardBackground }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .id(kind)
        .transition(.scaled(0.96, reduced: reduceMotion))
    }

    /// Kartu shalat memakai warna langit sesuai waktunya (gaya "Langit").
    @ViewBuilder
    private var cardBackground: some View {
        if kind == .prayer, let name = AppServices.shared.prayer.cardPrayer?.name {
            ZStack {
                LinearGradient(colors: PrayerTheme.sky(name), startPoint: .top, endPoint: .bottom)
                if name.sunArc == nil { StarField() }
            }
        } else {
            Color.white.opacity(0.06)
        }
    }
}

private struct CardLabel: View {
    let title: String
    let symbol: String
    var tint: Color = .secondary

    var body: some View {
        Label(title, systemImage: symbol)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(tint)
            .lineLimit(1)
    }
}

private struct CardButton: View {
    let title: String
    let symbol: String
    var tint: Color = .white
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(prominent ? tint.opacity(0.9) : .white.opacity(0.12), in: Capsule())
                .foregroundStyle(prominent ? .black : .primary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Sesi fokus berjalan (atau kapsul timer diklik): timer besar dengan kontrolnya.
private struct TimerCard: View {
    @Environment(FocusTimer.self) private var timer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(timer.formattedRemaining)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .numericTransition(reduced: reduceMotion)
                FittedToMeetingIndicator()
                Spacer(minLength: 0)
                Image(systemName: timer.phase.symbol)
                    .foregroundStyle(timer.phase.tint)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(timer.accessibilityDescription)
            FocusTaskBadge()
            ProgressView(value: timer.progress)
                .tint(timer.phase.tint)
                .accessibilityHidden(true) // sudah dibacakan bersama angka timer
            HStack(spacing: 6) {
                RoundIconButton(symbol: "arrow.counterclockwise", help: "Reset", action: timer.reset)
                    .disabled(timer.state == .idle)
                Button(action: timer.toggle) {
                    Label(timer.state == .running ? "Jeda" : "Mulai",
                          systemImage: timer.state == .running ? "pause.fill" : "play.fill")
                        .font(.callout.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background(timer.phase.tint.opacity(0.9), in: Capsule())
                        .foregroundStyle(.black)
                }
                .buttonStyle(.plain)
                RoundIconButton(symbol: "forward.end.fill", help: String(localized: "Lewati"), action: timer.skip)
            }
        }
    }
}

private struct RoundIconButton: View {
    let symbol: String
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 26, height: 26)
                .background(.white.opacity(0.1), in: Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }
}

private struct PrayerCard: View {
    private var prayer: PrayerService { AppServices.shared.prayer }

    var body: some View {
        if let time = prayer.cardPrayer {
            let arrived = time.date <= prayer.now
            VStack(alignment: .leading, spacing: 8) {
                Text(arrived ? "SUDAH MASUK" : "SEBENTAR LAGI")
                    .font(.caption2.weight(.bold))
                    .tracking(1)
                    .opacity(0.75)
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(time.name.title)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                        Text(detail(time, arrived: arrived))
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .opacity(0.9)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: time.name.sunArc == nil ? "moon.fill" : "sun.max.fill")
                        .font(.title2)
                        .foregroundStyle(time.name.sunArc == nil ? Color.white : Color(red: 1, green: 0.88, blue: 0.5))
                        .shadow(color: .white.opacity(0.5), radius: 8)
                        .accessibilityHidden(true)
                }
                Spacer(minLength: 0)
                if arrived {
                    CardButton(title: String(localized: "Sudah shalat"), symbol: "checkmark", tint: .white, prominent: true) {
                        prayer.markPrayed(time)
                    }
                }
            }
            .foregroundStyle(.white)
            .accessibilityElement(children: .contain)
        }
    }

    private func detail(_ time: PrayerTime, arrived: Bool) -> String {
        let clock = time.date.formatted(date: .omitted, time: .shortened)
        if arrived { return String(localized: "Masuk \(clock)") }
        let minutes = max(1, Int((time.date.timeIntervalSince(prayer.now) / 60).rounded(.up)))
        return String(localized: "\(clock) · \(minutes) menit lagi")
    }
}

private struct MeetingCard: View {
    private var meeting: MeetingInfo? { AppServices.shared.calendar.highlighted }

    var body: some View {
        if let meeting {
            VStack(alignment: .leading, spacing: 8) {
                CardLabel(title: meeting.isOngoing ? String(localized: "Meeting berlangsung") : String(localized: "Meeting berikutnya"),
                          symbol: "calendar", tint: meeting.color)
                HStack(spacing: 8) {
                    Capsule()
                        .fill(meeting.color)
                        .frame(width: 4, height: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(meeting.title)
                            .font(.headline)
                            .lineLimit(2)
                        Text("\(meeting.start.formatted(date: .omitted, time: .shortened)) · \(meeting.relativeText)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
                if let url = meeting.joinURL {
                    CardButton(title: String(localized: "Gabung"), symbol: "video.fill", tint: meeting.color, prominent: true) {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
    }
}

private struct BuildCard: View {
    private var services: AppServices { .shared }

    var body: some View {
        if let build = services.builds.lastBuild {
            let tint: Color = switch build.status {
            case .succeeded: .green
            case .failed: .red
            case .cancelled: .secondary
            }
            VStack(alignment: .leading, spacing: 6) {
                CardLabel(title: "Build \(build.end.formatted(.relative(presentation: .named)))",
                          symbol: "hammer.fill", tint: tint)
                HStack(spacing: 8) {
                    Image(systemName: build.status.symbol)
                        .font(.title2)
                        .foregroundStyle(tint)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(build.status == .failed ? String(localized: "Gagal · \(build.errors) error") : build.status.title)
                            .font(.headline)
                        Text("\(build.scheme) · \(build.duration.buildDuration)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Text("Hari ini \(services.todayBuildSeconds().buildDuration) menunggu build")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    CardButton(title: "Xcode", symbol: "hammer", tint: tint, prominent: build.status == .failed) {
                        services.activateXcode()
                    }
                    CardButton(title: String(localized: "Riwayat"), symbol: "chart.bar") {
                        services.openDashboard(.builds)
                    }
                }
            }
        }
    }
}

private struct MediaCard: View {
    private var monitor: NowPlayingMonitor { AppServices.shared.nowPlaying }

    var body: some View {
        if let media = monitor.current {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    CardLabel(title: String(localized: "Sedang diputar"), symbol: "music.note", tint: media.tint)
                    Spacer(minLength: 0)
                    MediaAnimationView(isPlaying: media.isPlaying, tint: media.tint, height: 12)
                }
                Button(action: monitor.activateSource) {
                    HStack(spacing: 10) {
                        MediaThumbnail(media: media, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(media.title ?? media.appName)
                                .font(.callout.weight(.semibold))
                                .lineLimit(2)
                            Text(media.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Buka \(media.appName)")
                Spacer(minLength: 0)
                if monitor.supportsControls {
                    HStack(spacing: 18) {
                        Spacer()
                        MediaControl(symbol: "backward.fill") { monitor.send(.previous) }
                        MediaControl(symbol: media.isPlaying ? "pause.fill" : "play.fill", large: true) { monitor.send(.playPause) }
                        MediaControl(symbol: "forward.fill") { monitor.send(.next) }
                        Spacer()
                    }
                }
            }
        }
    }
}

private struct MediaControl: View {
    let symbol: String
    var large = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: large ? 18 : 13, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: large ? 32 : 26, height: large ? 32 : 26)
                .background(.white.opacity(isHovered ? 0.15 : 0), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(label)
        .accessibilityLabel(label)
    }

    private var label: String {
        switch symbol {
        case "backward.fill": String(localized: "Lagu sebelumnya")
        case "forward.fill": String(localized: "Lagu berikutnya")
        case "pause.fill": "Jeda"
        default: "Putar"
        }
    }
}

/// Tidak ada yang mendesak: ringkasan hari ini dan ajakan mulai fokus.
private struct SummaryCard: View {
    @Environment(FocusTimer.self) private var timer
    @AppStorage(Preferences.dailyGoalMinutesKey) private var goal = 120
    @AppStorage(Preferences.focusMinutesKey) private var focusMinutes = 25
    @Query(sort: \FocusSession.startedAt, order: .reverse) private var sessions: [FocusSession]

    var body: some View {
        let stats = FocusStats(sessions: sessions)
        VStack(alignment: .leading, spacing: 8) {
            CardLabel(title: String(localized: "Hari ini"), symbol: "sun.max.fill", tint: .orange)
            HStack(spacing: 12) {
                GoalRing(showsLabel: false, lineWidth: 5, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(stats.today) / \(goal) menit")
                        .font(.headline)
                        .monospacedDigit()
                    if stats.streak > 0 {
                        Label("\(stats.streak) hari berturut-turut", systemImage: "flame.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    } else {
                        Text("Belum ada sesi hari ini")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Spacer(minLength: 0)
            CardButton(title: String(localized: "Mulai fokus \(focusMinutes) menit"), symbol: "play.fill", tint: .orange, prominent: true) {
                timer.start()
            }
        }
    }
}

/// Kapsul timer di header: selalu ada, jadi timer tidak pernah hilang.
/// Klik angkanya untuk menampilkan kartu timer; klik ▶︎ untuk mulai/jeda.
struct TimerPill: View {
    @Binding var pinned: Bool
    @Environment(FocusTimer.self) private var timer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 4) {
            Button {
                withAnimation(Motion.animation(.snappy, reduced: reduceMotion)) { pinned.toggle() }
            } label: {
                HStack(spacing: 5) {
                    ZStack {
                        Circle().stroke(.white.opacity(0.2), lineWidth: 2)
                        Circle()
                            .trim(from: 0, to: timer.progress)
                            .stroke(timer.phase.tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: 11, height: 11)
                    Text(timer.formattedRemaining)
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .numericTransition(reduced: reduceMotion)
                        .foregroundStyle(timer.state == .idle ? .secondary : .primary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(pinned ? "Kembali ke kartu otomatis" : "Tampilkan timer")
            .accessibilityLabel(timer.accessibilityDescription)
            .accessibilityHint(pinned ? "Kembali ke kartu otomatis" : "Tampilkan kartu timer")

            Button(action: timer.toggle) {
                Image(systemName: timer.state == .running ? "pause.fill" : "play.fill")
                    .font(.system(size: 9, weight: .bold))
                    .frame(width: 18, height: 18)
                    .background(timer.phase.tint.opacity(0.9), in: Circle())
                    .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .help(timer.state == .running ? "Jeda" : "Mulai fokus")
            .accessibilityLabel(timer.state == .running ? "Jeda timer" : "Mulai timer")
        }
        .padding(.leading, 8)
        .padding(.trailing, 3)
        .frame(height: 24)
        .background(.white.opacity(pinned ? 0.18 : 0.1), in: Capsule())
    }
}

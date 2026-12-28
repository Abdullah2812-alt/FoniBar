//
//  Notifier.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import UserNotifications

enum Notifier {
    static func requestAuthorization() {
        Task {
            _ = try? await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
        }
    }

    static func goalReached(minutes: Int) {
        post(title: "Target harian tercapai 🎉", body: "\(minutes) menit fokus hari ini. Mantap!")
    }

    static func distraction(appName: String, remaining: String) {
        post(title: "Lagi fokus, nih", body: "\(appName) ada di daftar pengalih. Sisa \(remaining).")
    }

    static func meetingSoon(_ meeting: MeetingInfo) {
        let time = meeting.start.formatted(date: .omitted, time: .shortened)
        post(title: "Meeting \(meeting.relativeText)", body: "\(meeting.title) mulai \(time).")
    }

    static func welcomeBack(away: TimeInterval) {
        post(title: "Timer dijeda otomatis", body: "Kamu pergi \(away.shortDuration). Lanjutkan dari menu bar saat siap.")
    }

    static func buildFinished(_ build: BuildEvent) {
        let title = build.status == .failed
            ? "Build gagal · \(build.errors) error"
            : "Build \(build.status.title.lowercased())"
        post(title: title, body: "\(build.scheme) selesai dalam \(build.duration.buildDuration).")
    }

    static func prayer(_ time: PrayerTime, arrived: Bool, pausedFocus: Bool) {
        let content = UNMutableNotificationContent()
        let clock = time.date.formatted(date: .omitted, time: .shortened)
        if arrived {
            content.title = "Waktu \(time.name.title)"
            content.body = pausedFocus ? "\(clock) · sesi fokus dijeda." : "Sudah masuk waktu \(time.name.title) (\(clock))."
            content.sound = .default
        } else {
            let minutes = max(1, Int((time.date.timeIntervalSinceNow / 60).rounded(.up)))
            content.title = "\(time.name.title) \(minutes) menit lagi"
            content.body = "Masuk pukul \(clock)."
        }
        let request = UNNotificationRequest(identifier: "prayer-\(time.id)-\(arrived)", content: content, trigger: nil)
        Task { try? await UNUserNotificationCenter.current().add(request) }
    }

    static func updateAvailable(version: String) {
        post(title: "Fonibar \(version) tersedia", body: "Buka Pengaturan → Umum untuk mengunduh versi terbaru.")
    }

    private static func post(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        Task {
            try? await UNUserNotificationCenter.current().add(request)
        }
    }

    static func phaseFinished(_ phase: TimerPhase, repo: RepoStatus? = nil) {
        let content = UNMutableNotificationContent()
        switch phase {
        case .focus:
            content.title = "Sesi fokus selesai"
            content.body = "Kerja bagus. Waktunya istirahat sebentar."
            // Momen yang pas untuk commit sebelum istirahat.
            if let repo, repo.totalChanges > 0 {
                content.body += " \(repo.totalChanges) file belum di-commit di \(repo.branchLabel)."
            }
        case .rest:
            content.title = "Istirahat selesai"
            content.body = "Siap untuk sesi fokus berikutnya?"
        }
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        Task {
            try? await UNUserNotificationCenter.current().add(request)
        }
    }
}

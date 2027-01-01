//
//  AccessibilityText.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

/// Kalimat untuk VoiceOver. Tampilan ringkas ("24:13", "↑2") enak dilihat
/// tapi aneh dibacakan, jadi versi lisan dibuat terpisah di sini.
nonisolated enum AccessibilityText {
    /// 1453 → "24 menit 13 detik", 3900 → "1 jam 5 menit", 45 → "45 detik".
    static func duration(_ seconds: Int) -> String {
        let seconds = max(0, seconds)
        let hours = seconds / 3600
        let minutes = seconds % 3600 / 60
        let rest = seconds % 60
        var parts: [String] = []
        if hours > 0 { parts.append(String(localized: "\(hours) jam")) }
        if minutes > 0 { parts.append(String(localized: "\(minutes) menit")) }
        // Detik tidak penting lagi kalau sudah berjam-jam.
        if rest > 0 && hours == 0 { parts.append(String(localized: "\(rest) detik")) }
        return parts.isEmpty ? String(localized: "0 detik") : parts.joined(separator: " ")
    }

    enum TimerState { case idle, running, paused }

    /// "Fokus berjalan, sisa 24 menit 13 detik, 40 persen".
    static func timer(phase: String, state: TimerState, remaining: Int, progress: Double) -> String {
        switch state {
        case .idle:
            return String(localized: "Timer \(phase.lowercased()) siap, \(duration(remaining))")
        case .running, .paused:
            let status = state == .running ? String(localized: "berjalan") : String(localized: "dijeda")
            let percent = Int((min(max(progress, 0), 1) * 100).rounded())
            return String(localized: "\(phase) \(status), sisa \(duration(remaining)), \(percent) persen")
        }
    }

    /// "Sedang diputar di Spotify: Judul, Artis".
    static func nowPlaying(app: String, title: String?, subtitle: String?, isPlaying: Bool) -> String {
        let status = isPlaying ? String(localized: "Sedang diputar") : String(localized: "Dijeda")
        let detail = [title, subtitle].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
        return detail.isEmpty ? String(localized: "\(status) di \(app)") : String(localized: "\(status) di \(app): \(detail)")
    }

    /// "Branch main, 3 file berubah, 2 commit belum di-push".
    static func repo(branch: String, changed: Int, ahead: Int, behind: Int) -> String {
        var parts = ["Branch \(branch)"]
        if changed > 0 { parts.append(String(localized: "\(changed) file berubah")) }
        if ahead > 0 { parts.append(String(localized: "\(ahead) commit belum di-push")) }
        if behind > 0 { parts.append(String(localized: "\(behind) commit baru di remote")) }
        return parts.joined(separator: ", ")
    }
}

extension AccessibilityText.TimerState {
    init(_ state: TimerState) {
        switch state {
        case .idle: self = .idle
        case .running: self = .running
        case .paused: self = .paused
        }
    }
}

extension FocusTimer {
    var accessibilityDescription: String {
        AccessibilityText.timer(phase: phase.title, state: .init(state),
                                remaining: Int(remaining.rounded(.up)), progress: progress)
    }
}

extension ClipKind {
    var accessibilityName: String {
        switch self {
        case .text: String(localized: "Teks")
        case .url: "Tautan"
        case .color: "Warna"
        case .code: "Kode"
        case .file: "File"
        }
    }
}

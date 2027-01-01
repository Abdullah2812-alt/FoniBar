//
//  FocusTimer.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation

enum TimerPhase {
    case focus, rest

    var title: String { self == .focus ? "Fokus" : String(localized: "Istirahat") }
    var symbol: String { self == .focus ? "brain.head.profile" : "cup.and.saucer.fill" }
}

enum TimerState {
    case idle, running, paused
}

@Observable
final class FocusTimer {
    private(set) var phase: TimerPhase = .focus
    private(set) var state: TimerState = .idle
    private(set) var remaining: TimeInterval
    private(set) var total: TimeInterval
    /// Tugas yang sedang dikerjakan; menit fokus dicatat ke sini.
    var focusTask: TaskItem?
    private(set) var distractions = 0
    /// Sesi ini dipendekkan agar selesai sebelum meeting berikutnya.
    private(set) var fittedToMeeting = false

    /// Batas maksimum durasi sesi fokus (detik), misalnya sampai meeting berikutnya.
    @ObservationIgnored var focusLimit: (() -> TimeInterval?)?

    /// Dipanggil saat satu fase habis: (fase, waktu mulai, durasi).
    @ObservationIgnored var onPhaseFinished: ((TimerPhase, Date, TimeInterval) -> Void)?

    // Hitung dari tanggal selesai, bukan menghitung mundur per detik,
    // supaya waktu tetap akurat walau Mac sempat sleep.
    @ObservationIgnored private var endDate: Date?
    @ObservationIgnored private var startedAt: Date?
    @ObservationIgnored private var ticker: Task<Void, Never>?

    init() {
        let seconds = TimeInterval(Preferences.focusMinutes * 60)
        remaining = seconds
        total = seconds
    }

    var progress: Double {
        total > 0 ? 1 - remaining / total : 0
    }

    var formattedRemaining: String {
        let seconds = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    func toggle() {
        state == .running ? pause() : start()
    }

    func start(minutes: Int? = nil) {
        switch state {
        case .running:
            return
        case .idle:
            if let minutes {
                phase = .focus
                total = TimeInterval(minutes * 60)
            } else {
                total = duration(for: phase)
            }
            fittedToMeeting = false
            if phase == .focus {
                distractions = 0
                // Sesi di bawah 5 menit tidak berguna; dalam kasus itu biarkan durasi penuh.
                if let limit = focusLimit?(), limit >= 5 * 60, limit < total {
                    total = limit
                    fittedToMeeting = true
                }
            }
            remaining = total
            startedAt = .now
        case .paused:
            break
        }
        endDate = .now.addingTimeInterval(remaining)
        state = .running
        startTicker()
    }

    /// Mulai sesi fokus baru dari awal, apa pun fase sebelumnya.
    func startFocus(minutes: Int? = nil) {
        phase = .focus
        reset()
        start(minutes: minutes)
    }

    /// Mulai sesi fokus untuk satu tugas. Kalau sudah fokus, cukup ganti tugasnya.
    func focus(on task: TaskItem) {
        focusTask = task
        guard !(state == .running && phase == .focus) else { return }
        phase = .focus
        reset()
        start()
    }

    func noteDistraction() {
        distractions += 1
    }

    /// Dipanggil saat tugas selesai atau dihapus.
    func release(_ task: TaskItem) {
        if focusTask === task { focusTask = nil }
    }

    func pause() {
        guard state == .running else { return }
        tick()
        ticker?.cancel()
        state = .paused
    }

    /// Jeda, lalu kembalikan waktu yang terpakai saat kamu sebenarnya sudah pergi.
    func pause(rewindingBy seconds: TimeInterval) {
        guard state == .running else { return }
        pause()
        remaining = min(total, remaining + seconds)
    }

    /// Hitung waktu tertentu sebagai fokus (misalnya waktu saat pergi tadi).
    /// Kalau melewati sisa waktu, sesi langsung selesai dan tercatat.
    func consume(_ seconds: TimeInterval) {
        guard state == .paused else { return }
        remaining = max(0, remaining - seconds)
        if remaining == 0 {
            endDate = .now
            state = .running
            tick()
        }
    }

    func reset() {
        ticker?.cancel()
        state = .idle
        fittedToMeeting = false
        total = duration(for: phase)
        remaining = total
    }

    func skip() {
        ticker?.cancel()
        phase = phase == .focus ? .rest : .focus
        reset()
    }

    /// Settings berubah: perbarui tampilan kalau timer belum jalan.
    func refreshIfIdle() {
        if state == .idle { reset() }
    }

    private func duration(for phase: TimerPhase) -> TimeInterval {
        let minutes = phase == .focus ? Preferences.focusMinutes : Preferences.breakMinutes
        return TimeInterval(minutes * 60)
    }

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                self?.tick()
            }
        }
    }

    private func tick() {
        guard let endDate else { return }
        remaining = max(0, endDate.timeIntervalSinceNow)
        if remaining == 0, state == .running {
            finish()
        }
    }

    private func finish() {
        ticker?.cancel()
        let finished = phase
        onPhaseFinished?(finished, startedAt ?? .now, total)

        phase = finished == .focus ? .rest : .focus
        reset()
        if Preferences.autoStartNext {
            start()
        }
    }
}

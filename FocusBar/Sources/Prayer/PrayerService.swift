//
//  PrayerService.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation

/// Kapan pengingat perlu muncul. Murni, supaya kasus seperti Mac bangun dari sleep bisa dites.
nonisolated enum PrayerEvents {
    enum Event: Equatable, Sendable {
        /// Beberapa menit sebelum masuk waktu.
        case reminder(PrayerTime)
        case arrived(PrayerTime)

        var key: String {
            switch self {
            case .reminder(let time): "r-\(time.id)"
            case .arrived(let time): "a-\(time.id)"
            }
        }
    }

    /// Lewat dari ini, "sudah masuk waktu" tidak diumumkan lagi (misalnya Mac baru bangun dari sleep).
    static let arrivalWindow: TimeInterval = 5 * 60

    static func due(
        now: Date,
        schedule: [PrayerTime],
        enabled: Set<PrayerName>,
        leadMinutes: Int,
        fired: Set<String>
    ) -> [Event] {
        var events: [Event] = []
        for time in schedule where time.name.isPrayer && enabled.contains(time.name) {
            let lead = TimeInterval(leadMinutes * 60)
            if leadMinutes > 0, now >= time.date - lead, now < time.date {
                events.append(.reminder(time))
            }
            if now >= time.date, now < time.date + arrivalWindow {
                events.append(.arrived(time))
            }
        }
        return events.filter { !fired.contains($0.key) }
    }
}

@Observable
final class PrayerService {
    /// Hari ini dan besok (untuk Subuh besok setelah Isya).
    private(set) var schedule: [PrayerTime] = []
    private(set) var today: [PrayerTime] = []
    private(set) var next: PrayerTime?
    private(set) var current: PrayerTime?
    /// Shalat yang sudah ditandai "Sudah shalat" (id jadwal).
    private(set) var prayed: Set<String> = []
    private(set) var now = Date.now

    var onEvent: ((PrayerEvents.Event) -> Void)?

    @ObservationIgnored private var fired: Set<String> = []
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var computedDay: DateComponents?

    var isEnabled: Bool { Preferences.prayerEnabled && location != nil }
    var location: PrayerLocation? { Preferences.prayerLocation }

    /// Kartu di notch: 15 menit sebelum, sampai 20 menit setelah masuk (kecuali sudah shalat).
    var cardPrayer: PrayerTime? {
        guard isEnabled else { return nil }
        if let current, now.timeIntervalSince(current.date) < 20 * 60, !prayed.contains(current.id) { return current }
        if let next, next.date.timeIntervalSince(now) <= 15 * 60 { return next }
        return nil
    }

    func start() {
        refresh()
        guard ticker == nil else { return }
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                self?.tick()
                try? await Task.sleep(for: .seconds(15), tolerance: .seconds(5))
            }
        }
    }

    /// Hitung ulang (pengaturan berubah, ganti hari, ganti zona waktu).
    func refresh() {
        guard isEnabled, let location else {
            schedule = []; today = []; next = nil; current = nil
            return
        }
        let now = Date.now
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        let settings = (method: Preferences.prayerMethod, hanafi: Preferences.prayerHanafiAsr, offsets: Preferences.prayerOffsets)
        today = PrayerCalculator.times(on: now, location: location, method: settings.method,
                                       hanafiAsr: settings.hanafi, offsets: settings.offsets)
        let tomorrowTimes = PrayerCalculator.times(on: tomorrow, location: location, method: settings.method,
                                                   hanafiAsr: settings.hanafi, offsets: settings.offsets)
        schedule = today + tomorrowTimes
        computedDay = dayComponents(now, location)
        update(now: now)
        // Jadwal baru: jangan umumkan ulang waktu yang sudah lewat saat pengaturan diubah.
        fired.formUnion(PrayerEvents.due(now: now, schedule: schedule, enabled: Set(PrayerName.prayers),
                                         leadMinutes: Preferences.prayerReminderMinutes, fired: [])
            .filter { if case .arrived(let time) = $0 { return now.timeIntervalSince(time.date) > 60 } else { return false } }
            .map(\.key))
    }

    func markPrayed(_ time: PrayerTime) {
        prayed.insert(time.id)
    }

    private func tick() {
        let now = Date.now
        if let location, dayComponents(now, location) != computedDay { refresh() }
        update(now: now)
        guard isEnabled else { return }
        let events = PrayerEvents.due(now: now, schedule: schedule, enabled: Preferences.prayerReminderPrayers,
                                      leadMinutes: Preferences.prayerReminderMinutes, fired: fired)
        for event in events {
            fired.insert(event.key)
            onEvent?(event)
        }
    }

    private func update(now: Date) {
        self.now = now
        next = PrayerCalculator.next(after: now, in: schedule)
        current = PrayerCalculator.current(at: now, in: schedule)
    }

    private func dayComponents(_ date: Date, _ location: PrayerLocation) -> DateComponents {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = location.timeZone
        return calendar.dateComponents([.year, .month, .day], from: date)
    }
}

extension PrayerTime {
    /// "Dzuhur 12:00"
    var label: String { "\(name.title) \(date.formatted(date: .omitted, time: .shortened))" }
}

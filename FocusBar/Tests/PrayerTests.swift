//
//  PrayerTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Waktu shalat")
struct PrayerTests {
    static let jakarta = PrayerLocation.preview

    /// Selisih (menit) setiap waktu terhadap jadwal resmi Kemenag Jakarta 2026.
    static func differences() -> [(date: String, prayer: PrayerName, minutes: Int)] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = jakarta.timeZone
        let parser = DateFormatter()
        parser.dateFormat = "yyyy-MM-dd HH:mm"
        parser.timeZone = jakarta.timeZone
        var result: [(String, PrayerName, Int)] = []
        for day in KemenagJakarta2026.days {
            let date = parser.date(from: "\(day.0) 12:00")!
            let times = PrayerCalculator.times(on: date, location: jakarta, method: .kemenag)
            let expected = [day.1, day.2, day.3, day.4, day.5, day.6]
            for (time, text) in zip(times, expected) {
                let official = parser.date(from: "\(day.0) \(text)")!
                result.append((day.0, time.name, Int((time.date.timeIntervalSince(official) / 60).rounded())))
            }
        }
        return result
    }

    @Test("Metode Kemenag cocok dengan jadwal resmi Jakarta 2026 (365 hari, maksimal selisih 1 menit)")
    func matchesKemenag() throws {
        let diffs = Self.differences()
        #expect(diffs.count == 365 * 6)
        let off = diffs.filter { abs($0.minutes) > 1 }
        #expect(off.isEmpty, "Meleset > 1 menit: \(off.prefix(10))")

        // Ringkasan untuk dicek manusia.
        var report = "Total: \(diffs.count)\n"
        for prayer in PrayerName.allCases {
            let values = diffs.filter { $0.prayer == prayer }.map(\.minutes)
            let exact = values.filter { $0 == 0 }.count
            report += "\(prayer.title): tepat \(exact)/365, selisih min \(values.min()!) max \(values.max()!)\n"
        }
        try report.write(toFile: "/private/tmp/claude-501/s/007097442492/scratchpad/prayer-report.txt", atomically: true, encoding: .utf8)
    }

    @Test("Urutan dan shalat berikutnya")
    func nextPrayer() throws {
        let day = ISO8601DateFormatter().date(from: "2026-12-26T05:00:00Z")! // 12:00 WIB
        let times = PrayerCalculator.times(on: day, location: Self.jakarta, method: .kemenag)
        #expect(times.map(\.name) == PrayerName.allCases)
        #expect(zip(times, times.dropFirst()).allSatisfy { $0.date < $1.date })
        let next = try #require(PrayerCalculator.next(after: day, in: times))
        #expect(next.name == .dhuhr || next.name == .asr)
        // Setelah Isya: tidak ada lagi hari ini.
        #expect(PrayerCalculator.next(after: times.last!.date.addingTimeInterval(60), in: times) == nil)
        // Antara terbit dan Dzuhur tidak ada shalat yang "sedang berjalan".
        let morning = times[1].date.addingTimeInterval(600)
        #expect(PrayerCalculator.current(at: morning, in: times) == nil)
        #expect(PrayerCalculator.current(at: times[3].date.addingTimeInterval(60), in: times)?.name == .asr)
    }

    @Test("Koreksi menit pengguna dan mazhab Asar")
    func adjustments() {
        let day = ISO8601DateFormatter().date(from: "2026-06-15T05:00:00Z")!
        let base = PrayerCalculator.times(on: day, location: Self.jakarta, method: .kemenag)
        let shifted = PrayerCalculator.times(on: day, location: Self.jakarta, method: .kemenag, offsets: [.maghrib: 3])
        #expect(shifted[4].date.timeIntervalSince(base[4].date) == 180)
        #expect(shifted[0].date == base[0].date)
        let hanafi = PrayerCalculator.times(on: day, location: Self.jakarta, method: .kemenag, hanafiAsr: true)
        #expect(hanafi[3].date > base[3].date)
    }

    @Test("Kiblat dari Jakarta sekitar 295° (barat laut)")
    func qibla() {
        let direction = PrayerCalculator.qibla(for: Self.jakarta)
        #expect((294...296).contains(direction))
    }

    @Test("Pengingat: sebelum, saat masuk, tidak dobel, tidak muncul setelah lewat lama")
    func events() {
        let dhuhr = PrayerTime(name: .dhuhr, date: Date(timeIntervalSince1970: 1_000_000))
        let sunrise = PrayerTime(name: .sunrise, date: dhuhr.date - 6 * 3600)
        let schedule = [sunrise, dhuhr]
        let all = Set(PrayerName.prayers)
        func due(_ offset: TimeInterval, enabled: Set<PrayerName> = all, lead: Int = 10, fired: Set<String> = []) -> [PrayerEvents.Event] {
            PrayerEvents.due(now: dhuhr.date + offset, schedule: schedule, enabled: enabled, leadMinutes: lead, fired: fired)
        }
        #expect(due(-11 * 60).isEmpty)
        #expect(due(-9 * 60) == [.reminder(dhuhr)])
        #expect(due(0) == [.arrived(dhuhr)])
        #expect(due(4 * 60) == [.arrived(dhuhr)])
        // Mac baru bangun 30 menit kemudian: jangan diumumkan.
        #expect(due(30 * 60).isEmpty)
        #expect(due(-5 * 60, fired: [PrayerEvents.Event.reminder(dhuhr).key]).isEmpty)
        #expect(due(-5 * 60, lead: 0).isEmpty)
        #expect(due(0, enabled: [.asr]).isEmpty)
        // Terbit tidak pernah diingatkan.
        #expect(PrayerEvents.due(now: sunrise.date, schedule: schedule, enabled: all, leadMinutes: 10, fired: []).isEmpty)
    }

    @Test("Kartu pintar shalat menang atas meeting, kalah dari timer")
    func smartCard() {
        #expect(SmartCardChooser.choose(timerActive: false, meeting: (.now, .now + 600), lastBuild: nil, hasMedia: true, prayerDue: true) == .prayer)
        #expect(SmartCardChooser.choose(timerActive: true, meeting: nil, lastBuild: nil, hasMedia: false, prayerDue: true) == .timer)
    }
}

@Suite struct LocationSearchTests {
    @Test func detailDropsCountry() {
        #expect(LocationNaming.detail("Tangerang Selatan, Banten, Indonesia") == "Tangerang Selatan, Banten")
        #expect(LocationNaming.detail("Indonesia") == "Indonesia")
        #expect(LocationNaming.detail("Kuala Lumpur, Malaysia") == "Kuala Lumpur, Malaysia")
        #expect(LocationNaming.detail("") == nil)
    }

    @Test func buildsLocationFromMapKitResult() throws {
        let tz = TimeZone(identifier: "Asia/Jakarta")
        let ciputat = try #require(LocationNaming.location(title: "Ciputat", subtitle: "Tangerang Selatan, Banten, Indonesia",
                                                           latitude: -6.31, longitude: 106.75, timeZone: tz))
        #expect(ciputat.name == "Ciputat")
        #expect(ciputat.detail == "Tangerang Selatan, Banten")
        #expect(ciputat.timeZoneID == "Asia/Jakarta")
        #expect(LocationNaming.location(title: "X", subtitle: "", latitude: 0, longitude: 0, timeZone: tz) == nil)
        #expect(LocationNaming.location(title: "X", subtitle: "", latitude: 95, longitude: 10, timeZone: tz) == nil)
    }

    @Test func oldSavedLocationStillDecodes() throws {
        let old = #"{"name":"Jakarta","latitude":-6.2,"longitude":106.8,"timeZoneID":"Asia/Jakarta"}"#
        let decoded = try JSONDecoder().decode(PrayerLocation.self, from: Data(old.utf8))
        #expect(decoded.name == "Jakarta")
        #expect(decoded.detail == nil)
    }
}

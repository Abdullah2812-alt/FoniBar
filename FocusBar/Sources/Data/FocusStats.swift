//
//  FocusStats.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

struct DayStat: Identifiable {
    let day: Date
    let minutes: Int
    var id: Date { day }
}

struct FocusStats {
    let sessions: [FocusSession]
    var calendar = Calendar.current
    var now = Date.now

    func minutes(on day: Date) -> Int {
        Int(sessions
            .filter { calendar.isDate($0.startedAt, inSameDayAs: day) }
            .reduce(0) { $0 + $1.duration } / 60)
    }

    var today: Int { minutes(on: now) }

    var distractionsToday: Int {
        sessions
            .filter { calendar.isDate($0.startedAt, inSameDayAs: now) }
            .reduce(0) { $0 + $1.distractions }
    }

    var thisWeek: Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return Int(sessions
            .filter { week.contains($0.startedAt) }
            .reduce(0) { $0 + $1.duration } / 60)
    }

    func lastDays(_ count: Int) -> [DayStat] {
        let start = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: start) else { return nil }
            return DayStat(day: day, minutes: minutes(on: day))
        }
    }

    /// Jumlah hari berturut-turut (sampai hari ini atau kemarin) yang ada sesi fokusnya.
    var streak: Int {
        let days = Set(sessions.map { calendar.startOfDay(for: $0.startedAt) })
        var day = calendar.startOfDay(for: now)
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: day),
                  days.contains(yesterday) else { return 0 }
            day = yesterday
        }
        var count = 0
        while days.contains(day) {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }
}

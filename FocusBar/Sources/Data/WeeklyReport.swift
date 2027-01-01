//
//  WeeklyReport.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

struct SessionSnapshot: Equatable {
    let start: Date
    let duration: TimeInterval
    let taskTitle: String?
    let distractions: Int

    init(start: Date, duration: TimeInterval, taskTitle: String? = nil, distractions: Int = 0) {
        self.start = start
        self.duration = duration
        self.taskTitle = taskTitle
        self.distractions = distractions
    }

    init(_ session: FocusSession) {
        self.init(
            start: session.startedAt,
            duration: session.duration,
            taskTitle: session.taskTitle,
            distractions: session.distractions
        )
    }
}

struct HeatCell: Identifiable, Equatable {
    /// 0 = hari pertama minggu (Senin untuk locale Indonesia).
    let weekday: Int
    let hour: Int
    let minutes: Double
    var id: String { "\(weekday)-\(hour)" }
}

struct TaskTotal: Identifiable, Equatable {
    let title: String
    let minutes: Int
    var id: String { title }
}

struct WeeklyReport {
    let week: DateInterval
    let calendar: Calendar
    let sessions: [SessionSnapshot]
    let previousWeekMinutes: Int

    init(sessions all: [SessionSnapshot], weekContaining date: Date, calendar: Calendar = .current) {
        self.calendar = calendar
        let week = calendar.dateInterval(of: .weekOfYear, for: date)
            ?? DateInterval(start: date, duration: 7 * 86_400)
        self.week = week
        self.sessions = all.filter { week.contains($0.start) }

        let previousStart = week.start.addingTimeInterval(-7 * 86_400)
        let previous = DateInterval(start: previousStart, end: week.start)
        previousWeekMinutes = Int(all
            .filter { previous.contains($0.start) && $0.start < week.start }
            .reduce(0) { $0 + $1.duration } / 60)
    }

    // MARK: - Ringkasan

    var totalMinutes: Int { Int(sessions.reduce(0) { $0 + $1.duration } / 60) }
    var sessionCount: Int { sessions.count }
    var distractions: Int { sessions.reduce(0) { $0 + $1.distractions } }

    var averageSessionMinutes: Int {
        sessionCount == 0 ? 0 : totalMinutes / sessionCount
    }

    /// Perubahan dibanding minggu lalu dalam persen; nil kalau minggu lalu kosong.
    var changeFromPreviousWeek: Int? {
        guard previousWeekMinutes > 0 else { return nil }
        let change = Double(totalMinutes - previousWeekMinutes) / Double(previousWeekMinutes) * 100
        return Int(change.rounded())
    }

    var days: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: week.start) }
    }

    var dailyMinutes: [DayStat] {
        days.map { day in
            let minutes = sessions
                .filter { calendar.isDate($0.start, inSameDayAs: day) }
                .reduce(0) { $0 + $1.duration } / 60
            return DayStat(day: day, minutes: Int(minutes))
        }
    }

    var bestDay: DayStat? {
        dailyMinutes.filter { $0.minutes > 0 }.max { $0.minutes < $1.minutes }
    }

    // MARK: - Heatmap

    /// Menit fokus per (hari, jam). Sesi yang melewati pergantian jam
    /// dibagi ke tiap jam sesuai porsinya.
    var heatmap: [HeatCell] {
        var buckets: [String: (weekday: Int, hour: Int, seconds: TimeInterval)] = [:]
        for session in sessions {
            var cursor = session.start
            let end = session.start.addingTimeInterval(session.duration)
            while cursor < end {
                guard let hourStart = calendar.dateInterval(of: .hour, for: cursor) else { break }
                let segmentEnd = min(end, hourStart.end)
                let weekday = weekdayIndex(of: cursor)
                let hour = calendar.component(.hour, from: cursor)
                let key = "\(weekday)-\(hour)"
                let previous = buckets[key]?.seconds ?? 0
                buckets[key] = (weekday, hour, previous + segmentEnd.timeIntervalSince(cursor))
                cursor = segmentEnd
            }
        }
        return buckets.values
            .map { HeatCell(weekday: $0.weekday, hour: $0.hour, minutes: $0.seconds / 60) }
            .sorted { ($0.weekday, $0.hour) < ($1.weekday, $1.hour) }
    }

    /// Rentang jam yang ditampilkan: minimal 08–18, melebar kalau ada data di luar itu.
    var hourRange: ClosedRange<Int> {
        let hours = heatmap.map(\.hour)
        return min(8, hours.min() ?? 8)...max(18, hours.max() ?? 18)
    }

    var peakHour: Int? {
        let totals = Dictionary(grouping: heatmap, by: \.hour)
            .mapValues { $0.reduce(0) { $0 + $1.minutes } }
        return totals.max { $0.value < $1.value }?.key
    }

    func weekdayIndex(of date: Date) -> Int {
        (calendar.component(.weekday, from: date) - calendar.firstWeekday + 7) % 7
    }

    // MARK: - Tugas

    var topTasks: [TaskTotal] {
        var totals: [String: TimeInterval] = [:]
        for session in sessions {
            guard let title = session.taskTitle else { continue }
            totals[title, default: 0] += session.duration
        }
        let list = totals.map { TaskTotal(title: $0.key, minutes: Int($0.value / 60)) }
        let sorted = list.sorted { first, second in
            first.minutes == second.minutes ? first.title < second.title : first.minutes > second.minutes
        }
        return Array(sorted.prefix(5))
    }

    // MARK: - Teks

    var rangeText: String {
        let last = week.end.addingTimeInterval(-1)
        let start = week.start.formatted(.dateTime.day().month(.abbreviated))
        let end = last.formatted(.dateTime.day().month(.abbreviated).year())
        return "\(start) – \(end)"
    }

    var markdown: String {
        var lines = [String(localized: "# Ringkasan Fokus · \(rangeText)"), ""]

        var total = String(localized: "- **Total fokus:** \(TimeInterval(totalMinutes * 60).shortDuration)")
        if let change = changeFromPreviousWeek {
            total += String(localized: " (\(change >= 0 ? "+" : "")\(change)% dari minggu lalu)")
        }
        lines.append(total)
        lines.append(String(localized: "- **Sesi:** \(sessionCount) · rata-rata \(averageSessionMinutes) menit"))
        lines.append(String(localized: "- **Gangguan:** \(distractions)"))
        if let best = bestDay {
            lines.append(String(localized: "- **Hari terbaik:** \(best.day.formatted(.dateTime.weekday(.wide))) (\(best.minutes) menit)"))
        }
        if let peak = peakHour {
            lines.append(String(localized: "- **Jam paling fokus:** \(String(format: "%02d.00", peak))–\(String(format: "%02d.00", (peak + 1) % 24))"))
        }

        lines += ["", String(localized: "## Per hari"), "", String(localized: "| Hari | Menit |"), "|---|---:|"]
        for day in dailyMinutes {
            lines.append("| \(day.day.formatted(.dateTime.weekday(.wide).day().month())) | \(day.minutes) |")
        }

        if !topTasks.isEmpty {
            lines += ["", String(localized: "## Tugas teratas"), ""]
            for (index, task) in topTasks.enumerated() {
                lines.append("\(index + 1). \(task.title) · \(TimeInterval(task.minutes * 60).shortDuration)")
            }
        }
        return lines.joined(separator: "\n") + "\n"
    }
}

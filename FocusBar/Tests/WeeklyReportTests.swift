//
//  WeeklyReportTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

/// Kalender tetap (Senin awal minggu, UTC) supaya hasil test tidak
/// bergantung pada locale atau zona waktu Mac yang menjalankannya.
private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.firstWeekday = 2
    calendar.timeZone = TimeZone(identifier: "UTC")!
    return calendar
}()

private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    // Desember 2026: tanggal 21 jatuh pada hari Senin.
    calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

private func session(_ day: Int, _ hour: Int, _ minute: Int = 0, minutes: Double, task: String? = nil, distractions: Int = 0) -> SessionSnapshot {
    SessionSnapshot(start: date(day, hour, minute), duration: minutes * 60, taskTitle: task, distractions: distractions)
}

@Suite("Ringkasan mingguan")
struct WeeklyReportTests {
    @Test("Hanya menghitung sesi di minggu yang dipilih")
    func filtersToWeek() {
        let sessions = [
            session(20, 9, minutes: 25),  // Minggu, masuk minggu sebelumnya
            session(21, 9, minutes: 25),  // Senin
            session(27, 22, minutes: 50), // Minggu, hari terakhir
            session(28, 9, minutes: 25),  // Senin minggu depan
        ]
        let report = WeeklyReport(sessions: sessions, weekContaining: date(23, 12), calendar: calendar)

        #expect(report.sessionCount == 2)
        #expect(report.totalMinutes == 75)
        #expect(report.averageSessionMinutes == 37)
        #expect(report.previousWeekMinutes == 25)
    }

    @Test("Perubahan dari minggu lalu dalam persen")
    func changeFromPreviousWeek() {
        let sessions = [
            session(15, 9, minutes: 60),
            session(22, 9, minutes: 90),
        ]
        let report = WeeklyReport(sessions: sessions, weekContaining: date(22, 9), calendar: calendar)
        #expect(report.changeFromPreviousWeek == 50)
    }

    @Test("Tanpa data minggu lalu, perubahan tidak dihitung")
    func noPreviousWeek() {
        let report = WeeklyReport(sessions: [session(22, 9, minutes: 30)], weekContaining: date(22, 9), calendar: calendar)
        #expect(report.changeFromPreviousWeek == nil)
    }

    @Test("Sesi yang melewati pergantian jam dibagi ke dua jam")
    func heatmapSplitsAcrossHours() {
        // Selasa 10:40 selama 40 menit → 20 menit di jam 10, 20 menit di jam 11.
        let report = WeeklyReport(sessions: [session(22, 10, 40, minutes: 40)], weekContaining: date(22, 9), calendar: calendar)
        let cells = report.heatmap

        #expect(cells.count == 2)
        #expect(cells[0] == HeatCell(weekday: 1, hour: 10, minutes: 20))
        #expect(cells[1] == HeatCell(weekday: 1, hour: 11, minutes: 20))
        #expect(report.hourRange == 8...18)
    }

    @Test("Senin adalah hari ke-0 saat minggu dimulai Senin")
    func weekdayIndex() {
        let report = WeeklyReport(sessions: [], weekContaining: date(22, 9), calendar: calendar)
        #expect(report.weekdayIndex(of: date(21, 9)) == 0)
        #expect(report.weekdayIndex(of: date(27, 9)) == 6)
        #expect(report.days.count == 7)
    }

    @Test("Rentang jam heatmap melebar mengikuti data")
    func hourRangeExpands() {
        let report = WeeklyReport(
            sessions: [session(22, 6, minutes: 30), session(23, 21, minutes: 30)],
            weekContaining: date(22, 9),
            calendar: calendar
        )
        #expect(report.hourRange == 6...21)
    }

    @Test("Tugas teratas diurutkan dari menit terbanyak")
    func topTasks() {
        let sessions = [
            session(21, 9, minutes: 25, task: "Desain"),
            session(21, 10, minutes: 50, task: "Review PR"),
            session(22, 9, minutes: 25, task: "Desain"),
            session(22, 10, minutes: 25),
        ]
        let report = WeeklyReport(sessions: sessions, weekContaining: date(22, 9), calendar: calendar)
        #expect(report.topTasks == [
            TaskTotal(title: "Desain", minutes: 50),
            TaskTotal(title: "Review PR", minutes: 50),
        ])
    }

    @Test("Hari terbaik, jam puncak, dan gangguan")
    func highlights() {
        let sessions = [
            session(21, 9, minutes: 25, distractions: 1),
            session(23, 14, minutes: 50, distractions: 2),
            session(23, 15, minutes: 25),
        ]
        let report = WeeklyReport(sessions: sessions, weekContaining: date(22, 9), calendar: calendar)
        #expect(report.bestDay?.minutes == 75)
        #expect(report.peakHour == 14)
        #expect(report.distractions == 3)
    }

    @Test("Markdown memuat ringkasan dan tabel per hari")
    func markdown() {
        let report = WeeklyReport(
            sessions: [session(22, 9, minutes: 45, task: "Menulis")],
            weekContaining: date(22, 9),
            calendar: calendar
        )
        let text = report.markdown
        #expect(text.hasPrefix("# Ringkasan Fokus"))
        #expect(text.contains("**Total fokus:** 45m"))
        #expect(text.contains("| Hari | Menit |"))
        #expect(text.contains("1. Menulis · 45m"))
    }
}

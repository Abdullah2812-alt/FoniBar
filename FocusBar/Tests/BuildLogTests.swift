//
//  BuildLogTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Log build Xcode")
struct BuildLogTests {
    /// Bentuk manifest sama seperti `LogStoreManifest.plist` asli.
    private func manifest(_ logs: [String: [String: Any]]) throws -> Data {
        try PropertyListSerialization.data(
            fromPropertyList: ["logFormatVersion": 11, "logs": logs],
            format: .xml,
            options: 0
        )
    }

    private func log(title: String = "Build FocusBar", start: Double, stop: Double,
                     status: String = "S", errors: Int = 0, warnings: Int = 0) -> [String: Any] {
        [
            "title": title,
            "timeStartedRecording": start,
            "timeStoppedRecording": stop,
            "domainType": "Xcode.IDEActivityLogDomainType.BuildLog",
            "schemeIdentifier-containerName": "FocusBar project",
            "schemeIdentifier-schemeName": "FocusBar",
            "primaryObservable": [
                "highLevelStatus": status,
                "totalNumberOfErrors": errors,
                "totalNumberOfWarnings": warnings,
            ],
        ]
    }

    @Test("Membaca build, urut dari yang paling awal selesai")
    func parsesBuilds() throws {
        let data = try manifest([
            "B": log(start: 1_000, stop: 1_042, status: "W", warnings: 3),
            "A": log(start: 500, stop: 506.5),
        ])
        let events = BuildLogParser.parse(manifest: data, fallbackProject: "x")

        #expect(events.map(\.id) == ["A", "B"])
        #expect(events[0].duration == 6.5)
        #expect(events[0].start == Date(timeIntervalSinceReferenceDate: 500))
        #expect(events[1].status == .succeeded)
        #expect(events[1].warnings == 3)
        #expect(events[1].project == "FocusBar")
        #expect(events[1].scheme == "FocusBar")
    }

    @Test("Clean diabaikan")
    func ignoresClean() throws {
        let data = try manifest(["C": log(title: "Clean FocusBar", start: 0, stop: 3)])
        #expect(BuildLogParser.parse(manifest: data, fallbackProject: "x").isEmpty)
    }

    @Test("Status build dari kode Xcode", arguments: [
        ("S", 0, BuildStatus.succeeded),
        ("W", 0, .succeeded),
        ("E", 2, .failed),
        ("S", 1, .failed),
        ("C", 0, .cancelled),
    ])
    func status(code: String, errors: Int, expected: BuildStatus) {
        #expect(BuildLogParser.status(code: code, errors: errors) == expected)
    }

    @Test("Nama project dari container")
    func projectName() {
        #expect(BuildLogParser.projectName("bri-mobile-ios workspace") == "bri-mobile-ios")
        #expect(BuildLogParser.projectName("FocusBar project") == "FocusBar")
        #expect(BuildLogParser.projectName("") == nil)
    }

    @Test("Data rusak menghasilkan daftar kosong")
    func invalidData() {
        #expect(BuildLogParser.parse(manifest: Data("x".utf8), fallbackProject: "x").isEmpty)
    }

    @Test("Format durasi build", arguments: [
        (4.4, "4d"),
        (59.6, "1m 00d"),
        (72.0, "1m 12d"),
        (3_725.0, "1j 2m"),
    ])
    func buildDuration(seconds: Double, expected: String) {
        #expect(seconds.buildDuration == expected)
    }
}

@Suite("Statistik build")
struct BuildStatsTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))!
    }

    private func build(_ id: String, day: Int, hour: Int = 10, seconds: Double,
                       project: String = "App", status: BuildStatus = .succeeded) -> BuildEvent {
        let start = date(day, hour)
        return BuildEvent(id: id, project: project, scheme: project, start: start,
                          end: start.addingTimeInterval(seconds), status: status, errors: 0, warnings: 0)
    }

    @Test("Total hari ini, minggu ini, rata-rata, dan gagal")
    func totals() {
        let builds = [
            build("1", day: 26, seconds: 60),
            build("2", day: 26, hour: 11, seconds: 120, status: .failed),
            build("3", day: 22, seconds: 30),  // Selasa, minggu yang sama
            build("4", day: 20, seconds: 600), // Minggu lalu
        ]
        let stats = BuildStats(builds: builds, calendar: calendar, now: date(26, 15))

        #expect(stats.today.count == 2)
        #expect(stats.totalSeconds(stats.today) == 180)
        #expect(stats.thisWeek.count == 3)
        #expect(stats.averageSeconds(stats.thisWeek) == 70)
        #expect(stats.failureCount(stats.thisWeek) == 1)
    }

    @Test("Hari tanpa build tetap muncul di grafik")
    func lastDays() {
        let stats = BuildStats(builds: [build("1", day: 26, seconds: 150)], calendar: calendar, now: date(26, 15))
        let days = stats.lastDays(3)
        #expect(days.map(\.minutes) == [0, 0, 3])
    }

    @Test("Per project diurutkan dari yang paling lama")
    func byProject() {
        let builds = [
            build("1", day: 26, seconds: 60, project: "A"),
            build("2", day: 26, seconds: 300, project: "B"),
            build("3", day: 26, seconds: 60, project: "A"),
        ]
        let stats = BuildStats(builds: builds, calendar: calendar, now: date(26, 15))
        #expect(stats.byProject(builds) == [
            .init(project: "B", seconds: 300, count: 1),
            .init(project: "A", seconds: 120, count: 2),
        ])
    }
}

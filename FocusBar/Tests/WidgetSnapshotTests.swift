//
//  WidgetSnapshotTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Snapshot widget")
struct WidgetSnapshotTests {
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000.4)

    private func make(state: WidgetSnapshot.State, remaining: TimeInterval, now: Date? = nil,
                      tasks: [String] = []) -> WidgetSnapshot {
        WidgetSnapshot.make(phase: .focus, state: state, remaining: remaining, total: 1500,
                            now: now ?? self.now, taskTitle: "Login", todayMinutes: 30,
                            goalMinutes: 120, streak: 2, openTasks: tasks)
    }

    @Test("Saat berjalan, simpan waktu selesai (dibulatkan) dan bukan sisa waktu")
    func runningUsesEndDate() {
        let snapshot = make(state: .running, remaining: 600)
        #expect(snapshot.endDate == Date(timeIntervalSinceReferenceDate: 800_000_600))
        #expect(snapshot.remaining == 0)
    }

    @Test("Detik demi detik selama berjalan, snapshot tidak berubah (tidak ada reload sia-sia)")
    func runningSnapshotIsStable() {
        let first = make(state: .running, remaining: 600)
        let later = make(state: .running, remaining: 590, now: now.addingTimeInterval(10))
        #expect(first == later)
    }

    @Test("Saat dijeda, simpan sisa waktu tanpa waktu selesai")
    func pausedKeepsRemaining() {
        let snapshot = make(state: .paused, remaining: 421)
        #expect(snapshot.endDate == nil)
        #expect(snapshot.formattedRemaining == "07:01")
    }

    @Test("Hanya 3 tugas yang dikirim, jumlah total tetap dicatat")
    func tasksAreTrimmed() {
        let snapshot = make(state: .idle, remaining: 1500, tasks: ["a", "b", "c", "d", "e"])
        #expect(snapshot.openTasks == ["a", "b", "c"])
        #expect(snapshot.openTaskCount == 5)
    }

    @Test("Progress target harian dibatasi 0...1")
    func goalProgress() {
        var snapshot = make(state: .idle, remaining: 1500)
        #expect(snapshot.goalProgress == 0.25)
        snapshot.todayMinutes = 500
        #expect(snapshot.goalProgress == 1)
        snapshot.goalMinutes = 0
        #expect(snapshot.goalProgress == 0)
    }

    @Test("JSON bolak-balik tanpa kehilangan data")
    func codableRoundTrip() throws {
        let snapshot = make(state: .running, remaining: 600, tasks: ["Review PR"])
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(WidgetSnapshot.self, from: encoder.encode(snapshot))
        #expect(decoded == snapshot)
    }
}

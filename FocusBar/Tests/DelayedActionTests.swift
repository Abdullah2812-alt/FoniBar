//
//  DelayedActionTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Testing
@testable import FocusBar

@MainActor @Suite struct DelayedActionTests {
    final class Counter { var value = 0 }

    @Test("Jadwal yang dibatalkan tidak menghalangi jadwal berikutnya (hover notch)")
    func cancelThenScheduleAgain() async throws {
        let action = DelayedAction()
        let count = Counter()
        action.schedule(after: .milliseconds(40)) { count.value += 1 }
        action.cancel()
        #expect(!action.isPending)
        try await Task.sleep(for: .milliseconds(80))
        #expect(count.value == 0)

        action.schedule(after: .milliseconds(10)) { count.value += 1 }
        try await Task.sleep(for: .milliseconds(100))
        #expect(count.value == 1)
        #expect(!action.isPending)
    }

    @Test("Jadwal kedua saat masih menunggu diabaikan")
    func ignoresWhilePending() async throws {
        let action = DelayedAction()
        let count = Counter()
        action.schedule(after: .milliseconds(20)) { count.value += 1 }
        action.schedule(after: .milliseconds(20)) { count.value += 10 }
        try await Task.sleep(for: .milliseconds(100))
        #expect(count.value == 1)
    }

    @Test("Bisa dijadwalkan ulang berkali-kali setelah selesai")
    func repeatsAfterFiring() async throws {
        let action = DelayedAction()
        let count = Counter()
        for _ in 0..<3 {
            action.schedule(after: .milliseconds(5)) { count.value += 1 }
            try await Task.sleep(for: .milliseconds(60))
        }
        #expect(count.value == 3)
    }
}

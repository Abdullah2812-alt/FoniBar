//
//  FocusTimerTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Timer fokus")
struct FocusTimerTests {
    @Test("Mulai dengan durasi tertentu selalu di fase fokus")
    func startFocusWithMinutes() {
        let timer = FocusTimer()
        timer.skip() // pindah ke fase istirahat dulu
        #expect(timer.phase == .rest)

        timer.startFocus(minutes: 10)
        #expect(timer.phase == .focus)
        #expect(timer.state == .running)
        #expect(timer.total == 600)
        timer.reset()
    }

    @Test("Durasi dipendekkan sampai meeting, tapi tidak di bawah 5 menit")
    func focusLimit() {
        let timer = FocusTimer()
        timer.focusLimit = { 17 * 60 }
        timer.startFocus(minutes: 25)
        #expect(timer.total == 17 * 60)
        #expect(timer.fittedToMeeting)
        timer.reset()

        timer.focusLimit = { 3 * 60 }
        timer.startFocus(minutes: 25)
        #expect(timer.total == 25 * 60)
        #expect(!timer.fittedToMeeting)
        timer.reset()
    }

    @Test("Jeda mundur mengembalikan waktu saat ditinggal")
    func pauseRewinding() {
        let timer = FocusTimer()
        timer.startFocus(minutes: 10)
        timer.pause(rewindingBy: 120)
        #expect(timer.state == .paused)
        // Tidak boleh melebihi durasi total.
        #expect(timer.remaining == 600)
    }

    @Test("Menghitung waktu pergi yang melewati sisa waktu menyelesaikan sesi")
    func consumeFinishesSession() {
        let timer = FocusTimer()
        var finished: (TimerPhase, TimeInterval)?
        timer.onPhaseFinished = { phase, _, duration in
            finished = (phase, duration)
        }

        timer.startFocus(minutes: 5)
        timer.pause()
        timer.consume(10 * 60)

        #expect(finished?.0 == .focus)
        #expect(finished?.1 == 300)
        #expect(timer.phase == .rest)
    }

    @Test("Menghitung sebagian waktu mengurangi sisa tanpa menyelesaikan")
    func consumePartial() {
        let timer = FocusTimer()
        timer.startFocus(minutes: 10)
        timer.pause()
        let before = timer.remaining
        timer.consume(120)
        #expect(abs(timer.remaining - (before - 120)) < 1)
        #expect(timer.state == .paused)
    }
}

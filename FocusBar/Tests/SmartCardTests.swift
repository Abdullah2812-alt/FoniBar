//
//  SmartCardTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Kartu pintar")
struct SmartCardTests {
    let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func choose(timer: Bool = false, meetingIn: TimeInterval? = nil, meetingLength: TimeInterval = 1800,
                        buildAgo: TimeInterval? = nil, buildFailed: Bool = false, media: Bool = false) -> SmartCardKind {
        SmartCardChooser.choose(
            timerActive: timer,
            meeting: meetingIn.map { (now.addingTimeInterval($0), now.addingTimeInterval($0 + meetingLength)) },
            lastBuild: buildAgo.map { (now.addingTimeInterval(-$0), buildFailed) },
            hasMedia: media,
            now: now
        )
    }

    @Test("Tidak ada apa-apa: ringkasan hari ini")
    func idle() { #expect(choose() == .summary) }

    @Test("Timer berjalan selalu menang")
    func timerWins() {
        #expect(choose(timer: true, meetingIn: 60, buildAgo: 10, buildFailed: true, media: true) == .timer)
    }

    @Test("Meeting tampil 15 menit sebelum mulai sampai selesai")
    func meetingWindow() {
        #expect(choose(meetingIn: 14 * 60, media: true) == .meeting)
        #expect(choose(meetingIn: -10 * 60, media: true) == .meeting)       // sedang berlangsung
        #expect(choose(meetingIn: 16 * 60, media: true) == .media)          // masih lama
        #expect(choose(meetingIn: -40 * 60, media: true) == .media)         // sudah selesai
    }

    @Test("Build baru selesai tampil 10 menit, build gagal 30 menit")
    func buildWindow() {
        #expect(choose(buildAgo: 5 * 60) == .build)
        #expect(choose(buildAgo: 15 * 60) == .summary)
        #expect(choose(buildAgo: 15 * 60, buildFailed: true) == .build)
        #expect(choose(buildAgo: 31 * 60, buildFailed: true) == .summary)
    }

    @Test("Meeting lebih penting dari build, build lebih penting dari musik")
    func priorities() {
        #expect(choose(meetingIn: 60, buildAgo: 60, media: true) == .meeting)
        #expect(choose(buildAgo: 60, media: true) == .build)
        #expect(choose(media: true) == .media)
    }
}

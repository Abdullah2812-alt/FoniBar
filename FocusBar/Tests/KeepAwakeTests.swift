//
//  KeepAwakeTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Jaga Mac tetap menyala")
struct KeepAwakeTests {
    @Test("Durasi dari teks", arguments: [
        ("30", 30.0), ("30m", 30), ("45menit", 45), ("2j", 120), ("2jam", 120), ("1h", 60), ("90min", 90),
    ])
    func durations(text: String, minutes: Double) {
        #expect(AwakeDuration.parse(text) == minutes * 60)
    }

    @Test("Teks yang bukan durasi ditolak; lebih dari sehari dibatasi")
    func invalidDurations() {
        #expect(AwakeDuration.parse("besok") == nil)
        #expect(AwakeDuration.parse("0") == nil)
        #expect(AwakeDuration.parse("2x") == nil)
        #expect(AwakeDuration.parse("100j") == TimeInterval(24 * 60 * 60))
    }

    @Test("Perintah awake di Quick Capture")
    func commands() {
        #expect(Command("awake") == .awake(.on(nil)))
        #expect(Command("awake 2j") == .awake(.on(7200)))
        #expect(Command("Awake OFF") == .awake(.off))
        #expect(Command("awake mati") == .awake(.off))
        // Kalimat biasa tetap jadi tugas.
        #expect(Command("awake pagi-pagi") == .task("awake pagi-pagi"))
        #expect(Command("awake jam 5 besok") == .task("awake jam 5 besok"))
    }

    @MainActor @Test("Status: manual menang atas sesi fokus")
    func status() {
        let keepAwake = KeepAwake()
        #expect(!keepAwake.isActive)
        keepAwake.setFocusHold(true)
        #expect(keepAwake.statusText() == "selama sesi fokus")
        keepAwake.start(for: nil)
        #expect(keepAwake.statusText() == "sampai dimatikan")
        keepAwake.stop()
        #expect(keepAwake.isActive) // sesi fokus masih menahan
        keepAwake.setFocusHold(false)
        #expect(!keepAwake.isActive)
    }
}

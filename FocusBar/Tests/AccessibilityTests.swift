//
//  AccessibilityTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import SwiftUI
import Testing
@testable import FocusBar

@Suite("Aksesibilitas")
struct AccessibilityTests {
    @Test("Durasi dibacakan dalam kata", arguments: [
        (1453, "24 menit 13 detik"), (45, "45 detik"), (3900, "1 jam 5 menit"),
        (3605, "1 jam"), (0, "0 detik"), (-3, "0 detik"), (1500, "25 menit"),
    ])
    func durations(seconds: Int, text: String) {
        #expect(AccessibilityText.duration(seconds) == text)
    }

    @Test("Timer: status, sisa waktu, dan persen")
    func timer() {
        #expect(AccessibilityText.timer(phase: "Fokus", state: .running, remaining: 1453, progress: 0.4)
                == "Fokus berjalan, sisa 24 menit 13 detik, 40 persen")
        #expect(AccessibilityText.timer(phase: "Istirahat", state: .paused, remaining: 60, progress: 1.2)
                == "Istirahat dijeda, sisa 1 menit, 100 persen")
        #expect(AccessibilityText.timer(phase: "Fokus", state: .idle, remaining: 1500, progress: 0)
                == "Timer fokus siap, 25 menit")
    }

    @Test("Media dan repo")
    func mediaAndRepo() {
        #expect(AccessibilityText.nowPlaying(app: "Spotify", title: "Lagu", subtitle: "Artis", isPlaying: true)
                == "Sedang diputar di Spotify: Lagu, Artis")
        #expect(AccessibilityText.nowPlaying(app: "Safari", title: nil, subtitle: nil, isPlaying: false) == "Dijeda di Safari")
        #expect(AccessibilityText.repo(branch: "main", changed: 3, ahead: 2, behind: 0)
                == "Branch main, 3 file berubah, 2 commit belum di-push")
        #expect(AccessibilityText.repo(branch: "dev", changed: 0, ahead: 0, behind: 0) == "Branch dev")
    }

    @MainActor @Test("Reduce Motion: transisi jadi pudar, animasi jadi singkat")
    func reduceMotion() {
        #expect(Motion.animation(.spring, reduced: true) == Motion.fade)
        #expect(Motion.animation(.spring, reduced: false) == .spring)
    }
}

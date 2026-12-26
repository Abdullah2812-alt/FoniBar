//
//  NotchPlacementTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import CoreGraphics
import Testing
@testable import FocusBar

@Suite("Pemilihan layar notch")
struct NotchPlacementTests {
    // Koordinat AppKit: titik (0,0) di kiri bawah layar utama.
    private let external = ScreenCandidate(frame: CGRect(x: 0, y: 0, width: 2560, height: 1440), hasNotch: false)
    private let macbook = ScreenCandidate(frame: CGRect(x: 2560, y: 0, width: 1512, height: 982), hasNotch: true)

    @Test("Otomatis memilih layar ber-notch walau bukan layar utama")
    func automaticPrefersNotch() {
        #expect(NotchScreenChooser.choose([external, macbook], placement: .automatic, mouse: .zero) == 1)
    }

    @Test("Otomatis tanpa notch sama sekali: layar utama")
    func automaticFallsBackToPrimary() {
        let second = ScreenCandidate(frame: CGRect(x: 2560, y: 0, width: 1920, height: 1080), hasNotch: false)
        #expect(NotchScreenChooser.choose([external, second], placement: .automatic, mouse: .zero) == 0)
    }

    @Test("Layar utama selalu index 0")
    func primary() {
        #expect(NotchScreenChooser.choose([external, macbook], placement: .primary, mouse: CGPoint(x: 3000, y: 500)) == 0)
    }

    @Test("Ikuti mouse, termasuk saat kursor menempel di tepi atas")
    func followMouse() {
        let screens = [external, macbook]
        #expect(NotchScreenChooser.choose(screens, placement: .followMouse, mouse: CGPoint(x: 100, y: 100)) == 0)
        #expect(NotchScreenChooser.choose(screens, placement: .followMouse, mouse: CGPoint(x: 3000, y: 500)) == 1)
        // y == maxY: kursor di tepi atas layar eksternal, tepat di area notch.
        #expect(NotchScreenChooser.choose(screens, placement: .followMouse, mouse: CGPoint(x: 1280, y: 1440)) == 0)
    }

    @Test("Tanpa layar sama sekali")
    func noScreens() {
        #expect(NotchScreenChooser.choose([], placement: .automatic, mouse: .zero) == nil)
    }

    // Tipe argumen sengaja CGFloat: di dalam #expect, Double tidak otomatis dikonversi.
    @Test("Tinggi notch virtual mengikuti menu bar", arguments: [
        (1440.0, 1415.0, 25.0) as (CGFloat, CGFloat, CGFloat),
        (1080.0, 1056.0, 24.0),
        (1440.0, 1440.0, 24.0), // menu bar disembunyikan otomatis
        (1440.0, 1300.0, 24.0), // nilai aneh: pakai batas wajar
    ])
    func virtualHeight(maxY: CGFloat, visibleMaxY: CGFloat, expected: CGFloat) {
        #expect(NotchScreenChooser.virtualHeight(frameMaxY: maxY, visibleMaxY: visibleMaxY) == expected)
    }
}

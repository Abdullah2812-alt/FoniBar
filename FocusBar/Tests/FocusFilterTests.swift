//
//  FocusFilterTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import CoreServices
import Testing
@testable import FocusBar

@Suite("Focus Filter")
struct FocusFilterTests {
    @Test("Nilai default berarti Focus mati")
    func defaultIsInactive() {
        let state = FocusFilterState()
        #expect(!state.isActive)
        state.apply(FocusFilterConfig(guardMode: .on), allowAutoStart: true, timerIsIdle: true)
        #expect(state.isActive)
        state.apply(FocusFilterConfig(), allowAutoStart: true, timerIsIdle: true)
        #expect(!state.isActive)
    }

    @Test("Sesi dimulai hanya saat Focus baru menyala dan timer diam")
    func autoStart() {
        let state = FocusFilterState()
        let on = FocusFilterConfig(startFocus: true, minutes: 50)

        #expect(state.apply(on, allowAutoStart: true, timerIsIdle: true))
        // Filter dijalankan ulang dengan nilai sama: jangan mulai sesi lagi.
        #expect(!state.apply(on, allowAutoStart: true, timerIsIdle: true))

        state.apply(FocusFilterConfig(), allowAutoStart: true, timerIsIdle: true)
        // Timer sedang jalan atau dijeda: biarkan.
        #expect(!state.apply(on, allowAutoStart: true, timerIsIdle: false))
    }

    @Test("Saat dipulihkan waktu app dibuka, sesi tidak dimulai otomatis")
    func restoreDoesNotStart() {
        let state = FocusFilterState()
        let on = FocusFilterConfig(startFocus: true)
        #expect(!state.apply(on, allowAutoStart: false, timerIsIdle: true))
        #expect(state.config == on)
    }

    @Test("Override penjaga fokus", arguments: [
        (GuardOverride.followSettings, true, true),
        (.followSettings, false, false),
        (.on, false, true),
        (.off, true, false),
    ])
    func guardOverride(mode: GuardOverride, preference: Bool, expected: Bool) {
        #expect(FocusFilterConfig(guardMode: mode).guardEnabled(preference: preference) == expected)
    }

    @Test("Override suara latar")
    func soundOverride() {
        #expect(FocusFilterConfig().ambientSound(preference: .pink) == .pink)
        #expect(FocusFilterConfig(sound: .brown).ambientSound(preference: .off) == .brown)
        #expect(FocusFilterConfig(sound: .off).ambientSound(preference: .pink) == .off)
    }

    @Test("Ringkasan untuk System Settings")
    func summary() {
        #expect(FocusFilterConfig().summary == "Tidak mengubah apa pun")
        #expect(FocusFilterConfig(startFocus: true, minutes: 50, guardMode: .on, sound: .brown).summary
                == "Mulai fokus 50 menit · penjaga fokus nyala · Brown noise")
        #expect(FocusFilterConfig(sound: .off).summary == "tanpa suara")
    }
}

@Suite("Izin")
struct PermissionTests {
    @Test("Kode Apple Events jadi status izin", arguments: [
        (OSStatus(0), PermissionState.granted),
        (-1743, .denied),
        (-1744, .notDetermined),
        (-600, .appNotRunning),
        (-50, .unavailable),
    ])
    func automationStatus(code: OSStatus, expected: PermissionState) {
        #expect(PermissionCenter.permissionState(for: code) == expected)
    }
}

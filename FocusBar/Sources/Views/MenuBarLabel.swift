//
//  MenuBarLabel.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Yang tampil di menu bar itu sendiri (di samping jam).
struct MenuBarLabel: View {
    let timer: FocusTimer
    var onReady: () -> Void = {}
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        content
            .onAppear {
                // Label menu bar selalu ada selama app jalan, jadi tempat yang pas
                // untuk "meminjamkan" openWindow ke bagian AppKit (notch).
                let openWindow = openWindow
                AppServices.shared.windowOpener = { id in openWindow(id: id) }
                let openSettings = openSettings
                AppServices.shared.settingsOpener = { openSettings() }
                if !Preferences.onboardingDone {
                    openWindow(id: WindowID.onboarding)
                    NSApp.activate()
                }
                onReady()
            }
    }

    @ViewBuilder
    private var content: some View {
        if timer.state == .idle {
            Image(systemName: "timer")
        } else {
            HStack(spacing: 4) {
                Image(systemName: timer.state == .paused ? "pause.fill" : timer.phase.symbol)
                Text(timer.formattedRemaining)
                    .monospacedDigit()
            }
        }
    }
}

//
//  HotKeyRecorder.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import Carbon.HIToolbox

/// Klik, lalu tekan kombinasi baru. Esc untuk batal.
struct HotKeyRecorder: View {
    @State private var combo = Preferences.hotKey
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            Button {
                isRecording ? stop() : start()
            } label: {
                Text(isRecording ? "Tekan kombinasi…" : combo.display)
                    .monospaced()
                    .frame(minWidth: 110)
            }
            if combo != .default && !isRecording {
                Button("Reset") {
                    save(.default)
                }
                .buttonStyle(.link)
            }
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        isRecording = true
        // Lepas hotkey lama supaya menekannya tidak membuka panel saat merekam.
        AppServices.shared.suspendHotKey()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stop()
            } else if let newCombo = HotKeyCombo(event: event) {
                save(newCombo)
                stop()
            } else {
                NSSound.beep()
            }
            return nil
        }
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        guard isRecording else { return }
        isRecording = false
        AppServices.shared.registerHotKey()
    }

    private func save(_ newCombo: HotKeyCombo) {
        combo = newCombo
        Preferences.hotKey = newCombo
        AppServices.shared.registerHotKey()
    }
}

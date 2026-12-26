//
//  FloatingPanel.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit

/// `.nonactivatingPanel`: bisa menerima ketikan tanpa merebut fokus dari app yang sedang dipakai.
final class FloatingPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 96),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
    }

    // NSPanel tanpa title bar biasa tidak bisa jadi key window; kita paksa bisa.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    // Klik di luar panel → tutup, seperti Spotlight.
    override func resignKey() {
        super.resignKey()
        close()
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }
}

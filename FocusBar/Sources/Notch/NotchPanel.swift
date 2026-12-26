//
//  NotchPanel.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit

/// Window transparan yang duduk di atas menu bar, menempel ke notch.
final class NotchPanel: NSPanel {
    var onResignKey: (() -> Void)?

    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        // Di atas menu bar, supaya bisa "keluar" dari notch.
        level = .mainMenu + 3
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = false
        // Saat collapsed, klik tembus ke apa pun di bawahnya.
        ignoresMouseEvents = true
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    // Biasanya AppKit menggeser window agar tidak menutupi menu bar. Di sini justru itu tujuannya.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }
}

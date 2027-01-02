//
//  QuickCaptureController.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftUI

final class QuickCaptureController {
    private var panel: FloatingPanel?

    var isVisible: Bool { panel?.isVisible ?? false }

    func toggle() {
        isVisible ? close() : show()
    }

    func show() {
        let panel = panel ?? FloatingPanel()
        self.panel = panel

        // View baru setiap kali dibuka: field kosong dan langsung fokus.
        let services = AppServices.shared
        services.projects.refreshIfStale()
        services.snippets.load()
        Task { await services.ports.load() }
        // Perintah "branch" butuh nama branch terbaru, bukan hasil cek semenit lalu.
        Task { await services.git.refresh() }
        let root = QuickCaptureView(
            onClose: { [weak self] in self?.close() },
            onHeightChange: { [weak self] height in self?.resize(toHeight: height) }
        )
            .environment(services.timer)
            .modelContainer(services.container)
        let hosting = NSHostingView(rootView: root)
        // Ukuran panel diatur sendiri lewat resize(toHeight:), bukan oleh SwiftUI.
        hosting.sizingOptions = []
        panel.contentView = hosting

        position(panel)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.close()
    }

    /// Memanjang ke bawah: tepi atas tetap di tempat.
    private func resize(toHeight height: CGFloat) {
        guard let panel, height > 0, abs(panel.frame.height - height) > 0.5 else { return }
        var frame = panel.frame
        frame.origin.y += frame.height - height
        frame.size.height = height
        panel.setFrame(frame, display: true)
    }

    /// Tengah horizontal, sedikit di atas tengah, di layar tempat kursor berada.
    private func position(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else { return }
        let size = panel.frame.size
        let origin = NSPoint(
            x: visible.midX - size.width / 2,
            y: visible.maxY - visible.height * 0.28 - size.height
        )
        panel.setFrameOrigin(origin)
    }
}

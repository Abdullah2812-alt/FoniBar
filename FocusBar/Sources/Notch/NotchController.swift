//
//  NotchController.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftUI

final class NotchController {
    let model = NotchModel()

    private var panel: NotchPanel?
    private var screen: NSScreen?
    private var monitors: [Any] = []
    private var screenObserver: NSObjectProtocol?
    private let expand = DelayedAction()
    private let collapse = DelayedAction()
    private var alertTask: Task<Void, Never>?
    private var flashTask: Task<Void, Never>?

    /// Notch sedang tampil di layar (fisik atau virtual) dan fiturnya aktif.
    var isActive: Bool { panel != nil && screen != nil }

    func setEnabled(_ enabled: Bool) {
        enabled ? enable() : disable()
    }

    private func enable() {
        guard panel == nil else { return }

        let panel = NotchPanel()
        panel.onResignKey = { [weak self] in
            self?.model.isEditing = false
            self?.collapseIfMouseOutside()
        }
        let services = AppServices.shared
        let hosting = NSHostingView(rootView: NotchView(model: model)
            .environment(services.timer)
            .environment(services.tray)
            .modelContainer(services.container))
        // Jangan biarkan SwiftUI mengubah ukuran window mengikuti konten.
        hosting.sizingOptions = []
        panel.contentView = hosting
        self.panel = panel

        // Monitor global untuk mouseMoved tidak butuh izin Accessibility.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { [weak self] event in
            self?.mouseMoved(isDragging: event.type == .leftMouseDragged)
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { [weak self] event in
            self?.mouseMoved(isDragging: event.type == .leftMouseDragged)
            return event
        }) {
            monitors.append(local)
        }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.layout() }
        }

        layout()
    }

    private func disable() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
        if let screenObserver { NotificationCenter.default.removeObserver(screenObserver) }
        screenObserver = nil
        panel?.close()
        panel = nil
        model.isExpanded = false
        AppServices.shared.git.isVisible = false
    }

    /// Dipanggil saat pilihan layar di Pengaturan berubah.
    func relayout() {
        layout()
    }

    /// Pilih layar sesuai pengaturan lalu tempelkan window di tengah atasnya.
    /// Layar tanpa notch mendapat notch virtual setinggi menu bar.
    private func layout() {
        guard let panel else { return }
        let screens = NSScreen.screens
        let candidates = screens.map { ScreenCandidate(frame: $0.frame, hasNotch: $0.safeAreaInsets.top > 0) }
        guard let index = NotchScreenChooser.choose(candidates, placement: Preferences.notchPlacement,
                                                    mouse: NSEvent.mouseLocation) else {
            screen = nil
            panel.orderOut(nil)
            return
        }
        let screen = screens[index]
        self.screen = screen

        if candidates[index].hasNotch {
            let left = screen.auxiliaryTopLeftArea?.width ?? 0
            let right = screen.auxiliaryTopRightArea?.width ?? 0
            model.notchSize = CGSize(
                width: screen.frame.width - left - right,
                height: screen.safeAreaInsets.top
            )
            model.isVirtual = false
        } else {
            model.notchSize = CGSize(
                width: NotchModel.virtualWidth,
                height: NotchScreenChooser.virtualHeight(frameMaxY: screen.frame.maxY,
                                                         visibleMaxY: screen.visibleFrame.maxY)
            )
            model.isVirtual = true
        }

        let size = NotchModel.windowSize
        let frame = NSRect(
            x: screen.frame.midX - size.width / 2,
            y: screen.frame.maxY - size.height,
            width: size.width,
            height: size.height
        )
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
    }

    // MARK: - Peringatan

    func present(_ alert: NotchAlert) {
        model.alert = alert
        setExpanded(true)
        alertTask?.cancel()
        alertTask = Task { [weak self] in
            try? await Task.sleep(for: alert.duration)
            guard !Task.isCancelled else { return }
            self?.dismissAlert()
        }
    }

    func flash(_ flash: NotchFlash) {
        model.flash = flash
        flashTask?.cancel()
        flashTask = Task { [weak self] in
            try? await Task.sleep(for: flash.duration)
            guard !Task.isCancelled else { return }
            self?.model.flash = nil
        }
    }

    func dismissAlert() {
        alertTask?.cancel()
        alertTask = nil
        model.alert = nil
        collapseIfMouseOutside()
    }

    // MARK: - Hover

    private func mouseMoved(isDragging: Bool) {
        guard let screen else { return }
        let mouse = NSEvent.mouseLocation

        // Mode "ikuti mouse": pindah layar hanya saat notch sedang tertutup.
        if Preferences.notchPlacement == .followMouse, !model.isExpanded,
           !ScreenCandidate(frame: screen.frame, hasNotch: false).contains(mouse) {
            layout()
            return
        }

        if model.isExpanded {
            if rect(for: NotchModel.expandedSize).insetBy(dx: -16, dy: -16).contains(mouse) {
                collapse.cancel()
            } else if !model.isEditing && model.alert == nil {
                scheduleCollapse()
            }
        } else {
            let isLive = AppServices.shared.timer.state != .idle || AppServices.shared.nowPlaying.current != nil
            if rect(for: model.collapsedSize(isLive: isLive)).insetBy(dx: -6, dy: -2).contains(mouse) {
                scheduleExpand(showTray: isDragging && Self.isDraggingFiles)
            } else {
                expand.cancel()
            }
        }
    }

    private func rect(for size: CGSize) -> NSRect {
        guard let screen else { return .zero }
        return NSRect(
            x: screen.frame.midX - size.width / 2,
            y: screen.frame.maxY - size.height,
            width: size.width,
            height: size.height
        )
    }

    private static var isDraggingFiles: Bool {
        NSPasteboard(name: .drag).canReadObject(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        )
    }

    private func scheduleExpand(showTray: Bool = false) {
        if showTray { model.tab = .tray }
        // Jeda kecil supaya tidak terbuka saat kursor cuma lewat.
        expand.schedule(after: .milliseconds(120)) { [weak self] in
            self?.setExpanded(true)
        }
    }

    private func scheduleCollapse() {
        collapse.schedule(after: .milliseconds(250)) { [weak self] in
            // Jangan tutup selama tombol mouse masih ditekan,
            // misalnya saat file sedang di-drag keluar dari tray.
            while NSEvent.pressedMouseButtons & 1 != 0, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(150))
            }
            guard let self, !Task.isCancelled else { return }
            if self.rect(for: NotchModel.expandedSize).contains(NSEvent.mouseLocation) { return }
            self.setExpanded(false)
        }
    }

    private func collapseIfMouseOutside() {
        guard model.isExpanded else { return }
        if !rect(for: NotchModel.expandedSize).contains(NSEvent.mouseLocation) {
            scheduleCollapse()
        }
    }

    /// Untuk VoiceOver: buka/tutup tanpa hover. Panel tetap terbuka sampai ditutup
    /// lagi atau kursor bergerak keluar.
    func setExpandedForAccessibility(_ expanded: Bool) {
        setExpanded(expanded)
    }

    private func setExpanded(_ expanded: Bool) {
        expand.cancel()
        collapse.cancel()
        guard let panel, model.isExpanded != expanded else { return }

        model.isExpanded = expanded
        AppServices.shared.git.isVisible = expanded
        panel.ignoresMouseEvents = !expanded

        if !expanded {
            model.isEditing = false
            model.isDropTargeted = false
            model.alert = nil
            if panel.isKeyWindow {
                // Kembalikan keyboard ke app yang tadi kamu pakai.
                panel.orderOut(nil)
                panel.orderFrontRegardless()
            }
        }
    }
}

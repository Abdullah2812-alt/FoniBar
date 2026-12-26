//
//  AppDelegate.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Preferences.registerDefaults()
        // Saat unit test, app hanya jadi "host": jangan pasang hotkey, notch, dll.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        UNUserNotificationCenter.current().delegate = self
        if Preferences.onboardingDone {
            Notifier.requestAuthorization()
        }
        AppServices.shared.start()
        observeWindows()
    }

    /// Dibuka lagi saat sudah jalan: jalan kembali ke Pengaturan kalau ikon menu bar disembunyikan.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !Preferences.showMenuBarIcon, !flag {
            AppServices.shared.openSettings()
        }
        return true
    }

    // Tanpa ini, notifikasi tidak muncul saat app sedang "aktif".
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    // MARK: - Dock icon

    /// App LSUIElement tidak punya ikon Dock/⌘Tab, jadi window-nya gampang hilang di belakang
    /// app lain. Selama ada window biasa yang terbuka, app jadi `.regular`.
    private func observeWindows() {
        let names = [NSWindow.didBecomeKeyNotification, NSWindow.willCloseNotification]
        for name in names {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                // Ditunda satu putaran: saat willClose, window masih terlihat.
                Task { @MainActor in self?.updateActivationPolicy() }
            }
        }
    }

    private func updateActivationPolicy() {
        let hasRegularWindow = NSApp.windows.contains { window in
            !(window is NSPanel)
                && window.isVisible
                && window.level == .normal
                && window.styleMask.contains(.titled)
        }
        let policy: NSApplication.ActivationPolicy = hasRegularWindow ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }
        NSApp.setActivationPolicy(policy)
        if policy == .regular {
            NSApp.activate()
        }
    }
}

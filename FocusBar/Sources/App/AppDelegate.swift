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
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return }
        UNUserNotificationCenter.current().delegate = self
        if Preferences.onboardingDone {
            Notifier.requestAuthorization()
        }
        AppServices.shared.start()
        observeWindows()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !Preferences.showMenuBarIcon, !flag {
            AppServices.shared.openSettings()
        }
        return true
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    // MARK: - Dock icon

    private func observeWindows() {
        let names = [NSWindow.didBecomeKeyNotification, NSWindow.willCloseNotification]
        for name in names {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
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

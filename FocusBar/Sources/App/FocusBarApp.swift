//
//  FocusBarApp.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData

@main
struct FocusBarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    private let services = AppServices.shared
    @AppStorage(Preferences.showMenuBarIconKey) private var showMenuBarIcon = true
    @AppStorage(Preferences.showNotchKey) private var showNotch = true
    /// Ikon selalu tampil sampai labelnya sempat muncul sekali (lihat MenuBarLabel).
    @State private var bridgeReady = false

    var body: some Scene {
        MenuBarExtra(isInserted: Binding(
            get: { MenuBarIconPolicy.isInserted(preference: showMenuBarIcon, notchEnabled: showNotch, bridgeReady: bridgeReady) },
            set: { showMenuBarIcon = $0 }
        )) {
            MenuContentView()
                .environment(services.timer)
                .modelContainer(services.container)
        } label: {
            MenuBarLabel(timer: services.timer) {
                // Ditunda sebentar supaya label sempat terpasang sebelum ikon disembunyikan.
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    bridgeReady = true
                }
            }
        }
        .menuBarExtraStyle(.window)

        Window("Fonibar", id: WindowID.dashboard) {
            DashboardView()
                .environment(services.timer)
                .modelContainer(services.container)
        }
        .defaultSize(width: 900, height: 640)
        .defaultLaunchBehavior(.suppressed)

        Window("Selamat datang", id: WindowID.onboarding) {
            OnboardingView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)

        Settings {
            SettingsView()
        }
    }
}

enum WindowID {
    static let dashboard = "dashboard"
    static let onboarding = "onboarding"
}

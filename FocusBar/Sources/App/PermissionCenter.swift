//
//  PermissionCenter.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import EventKit
import Observation
import ServiceManagement
import UserNotifications

nonisolated enum PermissionState: Equatable, Sendable {
    case granted
    case denied
    case notDetermined
    /// Automation hanya bisa dicek saat app tujuannya sedang jalan.
    case appNotRunning
    case unavailable
}

nonisolated enum Permission: String, CaseIterable, Identifiable, Sendable {
    case notifications, calendar, automationXcode, automationSafari, automationChrome, automationMusic, automationSpotify, loginItem

    var id: Self { self }

    var title: String {
        switch self {
        case .notifications: String(localized: "Notifikasi")
        case .calendar: String(localized: "Kalender")
        case .automationXcode: String(localized: "Kontrol Xcode")
        case .automationSafari: String(localized: "Kontrol Safari")
        case .automationChrome: String(localized: "Kontrol Chrome")
        case .automationMusic: String(localized: "Kontrol Music")
        case .automationSpotify: String(localized: "Kontrol Spotify")
        case .loginItem: String(localized: "Buka saat login")
        }
    }

    var reason: String {
        switch self {
        case .notifications: String(localized: "Sesi selesai, target harian, build selesai")
        case .calendar: String(localized: "Pengingat meeting dan memendekkan sesi sebelum meeting")
        case .automationXcode: String(localized: "Membaca project yang terbuka untuk info git")
        case .automationSafari, .automationChrome: String(localized: "Situs pengalih saat fokus, judul video yang diputar")
        case .automationMusic, .automationSpotify: String(localized: "Tombol putar/jeda dan cover album di notch")
        case .loginItem: String(localized: "Fonibar langsung siap saat Mac menyala")
        }
    }

    var symbol: String {
        switch self {
        case .notifications: "bell.badge"
        case .calendar: "calendar"
        case .automationXcode: "hammer"
        case .automationSafari: "safari"
        case .automationChrome: "globe"
        case .automationMusic: "music.note"
        case .automationSpotify: "headphones"
        case .loginItem: "power"
        }
    }

    var bundleID: String? {
        switch self {
        case .automationXcode: "com.apple.dt.Xcode"
        case .automationSafari: "com.apple.Safari"
        case .automationChrome: "com.google.Chrome"
        case .automationMusic: "com.apple.Music"
        case .automationSpotify: "com.spotify.client"
        default: nil
        }
    }

    var settingsURL: URL? {
        let anchor = switch self {
        case .notifications: "com.apple.Notifications-Settings.extension"
        case .calendar: "com.apple.settings.PrivacySecurity.extension?Privacy_Calendars"
        case .automationXcode, .automationSafari, .automationChrome, .automationMusic, .automationSpotify: "com.apple.settings.PrivacySecurity.extension?Privacy_Automation"
        case .loginItem: "com.apple.LoginItems-Settings.extension"
        }
        return URL(string: "x-apple.systempreferences:\(anchor)")
    }
}

@Observable
final class PermissionCenter {
    private(set) var states: [Permission: PermissionState] = [:]

    func state(_ permission: Permission) -> PermissionState {
        states[permission] ?? .notDetermined
    }

    /// Hanya izin Automation untuk app yang terpasang yang relevan ditampilkan.
    var relevant: [Permission] {
        Permission.allCases.filter { permission in
            guard let bundleID = permission.bundleID else { return true }
            return NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
        }
    }

    func refresh() async {
        var result: [Permission: PermissionState] = [:]

        let settings = await UNUserNotificationCenter.current().notificationSettings()
        result[.notifications] = switch settings.authorizationStatus {
        case .authorized, .provisional: .granted
        case .denied: .denied
        default: .notDetermined
        }

        result[.calendar] = switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: .granted
        case .notDetermined: .notDetermined
        default: .denied
        }

        result[.loginItem] = switch SMAppService.mainApp.status {
        case .enabled: .granted
        case .requiresApproval: .denied
        default: .notDetermined
        }

        for permission in Permission.allCases {
            guard let bundleID = permission.bundleID else { continue }
            result[permission] = await Self.automationState(bundleID: bundleID, ask: false)
        }
        states = result
    }

    /// Meminta izin; macOS hanya menampilkan dialog sekali. Setelah ditolak,
    /// satu-satunya jalan adalah System Settings.
    func request(_ permission: Permission) async {
        switch state(permission) {
        case .denied:
            if let url = permission.settingsURL { NSWorkspace.shared.open(url) }
            return
        case .appNotRunning:
            if let bundleID = permission.bundleID,
               let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                let configuration = NSWorkspace.OpenConfiguration()
                configuration.activates = false
                _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: configuration)
                try? await Task.sleep(for: .seconds(2))
            }
        default:
            break
        }

        switch permission {
        case .notifications:
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        case .calendar:
            await AppServices.shared.calendar.requestAccess()
            UserDefaults.standard.set(true, forKey: Preferences.calendarEnabledKey)
        case .loginItem:
            try? SMAppService.mainApp.register()
        case .automationXcode, .automationSafari, .automationChrome, .automationMusic, .automationSpotify:
            if let bundleID = permission.bundleID {
                _ = await Self.automationState(bundleID: bundleID, ask: true)
            }
        }
        await refresh()
    }

    /// Dengan ask = true fungsi ini menunggu jawaban user, jadi dijalankan di luar main thread.
    nonisolated static func automationState(bundleID: String, ask: Bool) async -> PermissionState {
        await Task.detached {
            var target = AEAddressDesc()
            let status: OSStatus = bundleID.withCString { pointer in
                guard AECreateDesc(DescType(typeApplicationBundleID), pointer, strlen(pointer), &target) == noErr else {
                    return OSStatus(procNotFound)
                }
                defer { AEDisposeDesc(&target) }
                return AEDeterminePermissionToAutomateTarget(&target, AEEventClass(typeWildCard), AEEventID(typeWildCard), ask)
            }
            return permissionState(for: status)
        }.value
    }

    nonisolated static func permissionState(for status: OSStatus) -> PermissionState {
        switch Int(status) {
        case Int(noErr): .granted
        case -1743: .denied          // errAEEventNotPermitted
        case -1744: .notDetermined   // errAEEventWouldRequireUserConsent
        case Int(procNotFound): .appNotRunning
        default: .unavailable
        }
    }
}

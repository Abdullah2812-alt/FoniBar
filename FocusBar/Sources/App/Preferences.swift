//
//  Preferences.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

enum Preferences {
    static let focusMinutesKey = "focusMinutes"
    static let breakMinutesKey = "breakMinutes"
    static let autoStartNextKey = "autoStartNext"
    static let showNotchKey = "showNotch"
    static let showMenuBarIconKey = "showMenuBarIcon"
    static let checkForUpdatesKey = "checkForUpdates"
    static let skippedUpdateVersionKey = "skippedUpdateVersion"
    static let guardEnabledKey = "guardEnabled"
    static let blockedAppsKey = "blockedApps"
    static let blockedSitesKey = "blockedSites"
    static let dailyGoalMinutesKey = "dailyGoalMinutes"
    static let calendarEnabledKey = "calendarEnabled"
    static let calendarIDsKey = "calendarIDs"
    static let meetingReminderMinutesKey = "meetingReminderMinutes"
    static let fitFocusToMeetingsKey = "fitFocusToMeetings"
    static let idlePauseMinutesKey = "idlePauseMinutes"
    static let ambientSoundKey = "ambientSound"
    static let ambientVolumeKey = "ambientVolume"
    static let notchPlacementKey = "notchPlacement"
    static let autoBackupKey = "autoBackup"
    static let onboardingDoneKey = "onboardingDone"
    static let showNowPlayingKey = "showNowPlaying"
    static let nowPlayingAnimationKey = "nowPlayingAnimation"
    static let clipboardHistoryKey = "clipboardHistory"
    static let nowPlayingColorKey = "nowPlayingColor"
    static let awakeDuringFocusKey = "awakeDuringFocus"
    static let pinnedProjectsKey = "pinnedProjects"
    static let prayerEnabledKey = "prayerEnabled"
    static let prayerLocationKey = "prayerLocation"
    static let prayerMethodKey = "prayerMethod"
    static let prayerHanafiAsrKey = "prayerHanafiAsr"
    static let prayerReminderMinutesKey = "prayerReminderMinutes"
    static let prayerReminderPrayersKey = "prayerReminderPrayers"
    static let prayerPauseFocusKey = "prayerPauseFocus"
    static let prayerOffsetsKey = "prayerOffsets"
    static let prayerAlertStyleKey = "prayerAlertStyle"
    static let buildAlertsKey = "buildAlerts"
    static let chargingAlertKey = "chargingAlert"
    static let lowBatteryAlertKey = "lowBatteryAlert"
    static let buildAlertMinSecondsKey = "buildAlertMinSeconds"
    static let hotKeyCodeKey = "hotKeyCode"
    static let hotKeyModifiersKey = "hotKeyModifiers"
    static let hotKeyLabelKey = "hotKeyLabel"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            focusMinutesKey: 25,
            breakMinutesKey: 5,
            autoStartNextKey: false,
            showNotchKey: true,
            showMenuBarIconKey: true,
            checkForUpdatesKey: true,
            guardEnabledKey: true,
            blockedAppsKey: [String](),
            blockedSitesKey: [String](),
            dailyGoalMinutesKey: 120,
            calendarEnabledKey: false,
            calendarIDsKey: [String](),
            meetingReminderMinutesKey: 5,
            fitFocusToMeetingsKey: true,
            idlePauseMinutesKey: 5,
            ambientSoundKey: AmbientSound.off.rawValue,
            ambientVolumeKey: 0.4,
            notchPlacementKey: NotchPlacement.automatic.rawValue,
            autoBackupKey: true,
            onboardingDoneKey: false,
            showNowPlayingKey: true,
            clipboardHistoryKey: true,
            nowPlayingColorKey: MediaColor.automatic,
            awakeDuringFocusKey: false,
            prayerEnabledKey: false,
            prayerMethodKey: PrayerMethod.kemenag.rawValue,
            prayerHanafiAsrKey: false,
            prayerReminderMinutesKey: 10,
            prayerReminderPrayersKey: PrayerName.prayers.map(\.rawValue),
            prayerPauseFocusKey: true,
            prayerAlertStyleKey: PrayerAlertStyle.sky.rawValue,
            nowPlayingAnimationKey: MediaAnimationStyle.bars.rawValue,
            buildAlertsKey: true,
            chargingAlertKey: true,
            lowBatteryAlertKey: true,
            buildAlertMinSecondsKey: 20,
            hotKeyCodeKey: Int(HotKeyCombo.default.keyCode),
            hotKeyModifiersKey: Int(HotKeyCombo.default.modifiers),
            hotKeyLabelKey: HotKeyCombo.default.keyLabel,
        ])
    }

    static var focusMinutes: Int { max(1, UserDefaults.standard.integer(forKey: focusMinutesKey)) }
    static var breakMinutes: Int { max(1, UserDefaults.standard.integer(forKey: breakMinutesKey)) }
    static var autoStartNext: Bool { UserDefaults.standard.bool(forKey: autoStartNextKey) }
    static var showNotch: Bool { UserDefaults.standard.bool(forKey: showNotchKey) }
    static var showMenuBarIcon: Bool { UserDefaults.standard.bool(forKey: showMenuBarIconKey) }
    static var checkForUpdates: Bool { UserDefaults.standard.bool(forKey: checkForUpdatesKey) }
    static var skippedUpdateVersion: String? {
        get { UserDefaults.standard.string(forKey: skippedUpdateVersionKey) }
        set { UserDefaults.standard.set(newValue, forKey: skippedUpdateVersionKey) }
    }
    static var guardEnabled: Bool { UserDefaults.standard.bool(forKey: guardEnabledKey) }
    static var dailyGoalMinutes: Int { max(1, UserDefaults.standard.integer(forKey: dailyGoalMinutesKey)) }

    /// 0 = mati.
    static var idlePauseMinutes: Int { UserDefaults.standard.integer(forKey: idlePauseMinutesKey) }
    static var ambientSound: AmbientSound {
        AmbientSound(rawValue: UserDefaults.standard.string(forKey: ambientSoundKey) ?? "") ?? .off
    }
    static var ambientVolume: Float { Float(UserDefaults.standard.double(forKey: ambientVolumeKey)) }

    static var clipboardHistory: Bool { UserDefaults.standard.bool(forKey: clipboardHistoryKey) }
    static var showNowPlaying: Bool { UserDefaults.standard.bool(forKey: showNowPlayingKey) }
    static var onboardingDone: Bool { UserDefaults.standard.bool(forKey: onboardingDoneKey) }
    static var autoBackup: Bool { UserDefaults.standard.bool(forKey: autoBackupKey) }
    static var notchPlacement: NotchPlacement {
        NotchPlacement(rawValue: UserDefaults.standard.string(forKey: notchPlacementKey) ?? "") ?? .automatic
    }
    static var buildAlerts: Bool { UserDefaults.standard.bool(forKey: buildAlertsKey) }
    static var chargingAlert: Bool { UserDefaults.standard.bool(forKey: chargingAlertKey) }
    static var lowBatteryAlert: Bool { UserDefaults.standard.bool(forKey: lowBatteryAlertKey) }
    static var buildAlertMinSeconds: Int { UserDefaults.standard.integer(forKey: buildAlertMinSecondsKey) }

    static var calendarEnabled: Bool { UserDefaults.standard.bool(forKey: calendarEnabledKey) }
    static var meetingReminderMinutes: Int { UserDefaults.standard.integer(forKey: meetingReminderMinutesKey) }
    static var fitFocusToMeetings: Bool { UserDefaults.standard.bool(forKey: fitFocusToMeetingsKey) }

    /// Kalender yang dipakai; kosong berarti semua kalender.
    static var calendarIDs: [String] {
        get { UserDefaults.standard.stringArray(forKey: calendarIDsKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: calendarIDsKey) }
    }

    /// Domain situs pengalih, misalnya "youtube.com".
    static var blockedSites: [String] {
        get { UserDefaults.standard.stringArray(forKey: blockedSitesKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: blockedSitesKey) }
    }

    /// Bundle ID app yang dianggap pengalih perhatian saat fokus.
    static var blockedApps: [String] {
        get { UserDefaults.standard.stringArray(forKey: blockedAppsKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: blockedAppsKey) }
    }

    static var hotKey: HotKeyCombo {
        get {
            let defaults = UserDefaults.standard
            return HotKeyCombo(
                keyCode: UInt32(defaults.integer(forKey: hotKeyCodeKey)),
                modifiers: UInt32(defaults.integer(forKey: hotKeyModifiersKey)),
                keyLabel: defaults.string(forKey: hotKeyLabelKey) ?? HotKeyCombo.default.keyLabel
            )
        }
        set {
            let defaults = UserDefaults.standard
            defaults.set(Int(newValue.keyCode), forKey: hotKeyCodeKey)
            defaults.set(Int(newValue.modifiers), forKey: hotKeyModifiersKey)
            defaults.set(newValue.keyLabel, forKey: hotKeyLabelKey)
        }
    }

    // MARK: Shalat

    static var prayerEnabled: Bool { UserDefaults.standard.bool(forKey: prayerEnabledKey) }

    static var prayerLocation: PrayerLocation? {
        get {
            UserDefaults.standard.data(forKey: prayerLocationKey).flatMap { try? JSONDecoder().decode(PrayerLocation.self, from: $0) }
        }
        set {
            UserDefaults.standard.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: prayerLocationKey)
        }
    }

    static var prayerMethod: PrayerMethod {
        PrayerMethod(rawValue: UserDefaults.standard.string(forKey: prayerMethodKey) ?? "") ?? .kemenag
    }

    static var prayerHanafiAsr: Bool { UserDefaults.standard.bool(forKey: prayerHanafiAsrKey) }
    static var prayerReminderMinutes: Int { UserDefaults.standard.integer(forKey: prayerReminderMinutesKey) }
    static var prayerPauseFocus: Bool { UserDefaults.standard.bool(forKey: prayerPauseFocusKey) }

    static var prayerReminderPrayers: Set<PrayerName> {
        get { Set((UserDefaults.standard.stringArray(forKey: prayerReminderPrayersKey) ?? []).compactMap(PrayerName.init(rawValue:))) }
        set { UserDefaults.standard.set(newValue.map(\.rawValue).sorted(), forKey: prayerReminderPrayersKey) }
    }

    /// Koreksi menit per waktu, di atas koreksi metode.
    static var prayerOffsets: [PrayerName: Int] {
        get {
            let raw = UserDefaults.standard.dictionary(forKey: prayerOffsetsKey) as? [String: Int] ?? [:]
            return Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in PrayerName(rawValue: key).map { ($0, value) } })
        }
        set {
            UserDefaults.standard.set(Dictionary(uniqueKeysWithValues: newValue.map { ($0.key.rawValue, $0.value) }), forKey: prayerOffsetsKey)
        }
    }
}

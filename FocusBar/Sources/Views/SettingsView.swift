//
//  SettingsView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import ServiceManagement

struct SettingsView: View {
    enum Tab: String, CaseIterable {
        case general, timer, focus, notch, calendar, prayer, developer, data, permissions
    }

    /// Tab terakhir yang dibuka diingat.
    @AppStorage("settingsTab") private var tab = Tab.general

    var body: some View {
        TabView(selection: $tab) {
            GeneralSettings()
                .tabItem { Label("Umum", systemImage: "gearshape") }
                .tag(Tab.general)
            TimerSettings()
                .tabItem { Label("Timer", systemImage: "timer") }
                .tag(Tab.timer)
            FocusSettings()
                .tabItem { Label("Fokus", systemImage: "shield.lefthalf.filled") }
                .tag(Tab.focus)
            NotchSettings()
                .tabItem { Label("Notch", systemImage: "rectangle.topthird.inset.filled") }
                .tag(Tab.notch)
            SettingsPage { CalendarSettingsSection() }
                .tabItem { Label("Kalender", systemImage: "calendar") }
                .tag(Tab.calendar)
            SettingsPage { PrayerSettingsSection() }
                .tabItem { Label("Shalat", systemImage: "moon.stars") }
                .tag(Tab.prayer)
            SettingsPage { BuildSettingsSection() }
                .tabItem { Label("Developer", systemImage: "hammer") }
                .tag(Tab.developer)
            SettingsPage { DataSettingsSection() }
                .tabItem { Label("Data", systemImage: "externaldrive") }
                .tag(Tab.data)
            SettingsPage {
                Section {
                    PermissionsList()
                } footer: {
                    Text("Semua izin opsional. Yang pernah ditolak hanya bisa diubah dari System Settings.")
                        .foregroundStyle(.secondary)
                }
            }
            .tabItem { Label("Izin", systemImage: "lock.shield") }
            .tag(Tab.permissions)
        }
        // Tinggi tetap: tab yang panjang bisa di-scroll, window tidak keluar layar.
        .frame(width: 640, height: 520)
    }
}

private struct SettingsPage<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form { content }
            .formStyle(.grouped)
    }
}

// MARK: - Umum

private struct GeneralSettings: View {
    @Environment(\.openWindow) private var openWindow
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @AppStorage(Preferences.showMenuBarIconKey) private var showMenuBarIcon = true
    @AppStorage(Preferences.showNotchKey) private var showNotch = true

    var body: some View {
        SettingsPage {
            Section {
                Toggle("Buka saat login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        setLaunchAtLogin(enabled)
                    }
                if let loginError {
                    Text(loginError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
                LabeledContent("Quick Capture") {
                    HotKeyRecorder()
                }
            } footer: {
                Text("Quick Capture: catat tugas atau jalankan perintah seperti \"fokus 25\" dan \"sim dark\" dari app mana pun.")
                    .foregroundStyle(.secondary)
            }

            UpdateSettingsSection()

            Section {
                Toggle("Tampilkan ikon di menu bar", isOn: Binding(
                    get: { showMenuBarIcon || !MenuBarIconPolicy.canHide(notchEnabled: showNotch) },
                    set: { showMenuBarIcon = $0 }
                ))
                .disabled(!MenuBarIconPolicy.canHide(notchEnabled: showNotch))
            } footer: {
                Group {
                    if !MenuBarIconPolicy.canHide(notchEnabled: showNotch) {
                        Text("Ikon wajib tampil selama notch dimatikan, supaya Fonibar tetap bisa dibuka.")
                    } else if !showMenuBarIcon {
                        Text("Semua tetap bisa diakses dari notch. Untuk membuka Pengaturan lagi, buka Fonibar dari Spotlight atau Launchpad.")
                    } else {
                        Text("Ikon menampilkan sisa waktu fokus. Matikan kalau cukup lewat notch.")
                    }
                }
                .foregroundStyle(.secondary)
            }

            Section {
                Button("Tampilkan panduan awal lagi") {
                    openWindow(id: WindowID.onboarding)
                    NSApp.activate()
                }
            }
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

// MARK: - Timer

private struct TimerSettings: View {
    @AppStorage(Preferences.focusMinutesKey) private var focusMinutes = 25
    @AppStorage(Preferences.breakMinutesKey) private var breakMinutes = 5
    @AppStorage(Preferences.autoStartNextKey) private var autoStartNext = false
    @AppStorage(Preferences.dailyGoalMinutesKey) private var dailyGoal = 120
    @AppStorage(Preferences.idlePauseMinutesKey) private var idlePauseMinutes = 5
    @AppStorage(Preferences.awakeDuringFocusKey) private var awakeDuringFocus = false
    @AppStorage(Preferences.ambientSoundKey) private var ambientSound = AmbientSound.off
    @AppStorage(Preferences.ambientVolumeKey) private var ambientVolume = 0.4

    var body: some View {
        SettingsPage {
            Section("Timer") {
                Stepper(value: $focusMinutes, in: 5...120, step: 5) {
                    LabeledContent("Durasi fokus", value: String(localized: "\(focusMinutes) menit"))
                }
                Stepper(value: $breakMinutes, in: 1...30) {
                    LabeledContent("Durasi istirahat", value: String(localized: "\(breakMinutes) menit"))
                }
                Toggle("Mulai fase berikutnya otomatis", isOn: $autoStartNext)
                Stepper(value: $dailyGoal, in: 15...600, step: 15) {
                    LabeledContent("Target harian", value: String(localized: "\(dailyGoal) menit"))
                }
                Picker("Jeda otomatis saat ditinggal", selection: $idlePauseMinutes) {
                    Text("Mati").tag(0)
                    Text("2 menit").tag(2)
                    Text("5 menit").tag(5)
                    Text("10 menit").tag(10)
                }
                Toggle("Jaga layar tetap menyala selama sesi fokus", isOn: $awakeDuringFocus)
                    .onChange(of: awakeDuringFocus) { AppServices.shared.updateKeepAwake() }
            }

            Section {
                Picker("Suara", selection: $ambientSound) {
                    ForEach(AmbientSound.allCases) { sound in
                        Text(sound.title).tag(sound)
                    }
                }
                if ambientSound != .off {
                    HStack {
                        Image(systemName: "speaker.fill")
                            .foregroundStyle(.secondary)
                        Slider(value: $ambientVolume, in: 0.05...1)
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text(ambientSound.detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Coba 3 detik") {
                            AppServices.shared.previewAmbient()
                        }
                    }
                }
            } header: {
                Text("Suara latar")
            } footer: {
                Text("Menyala otomatis selama fase fokus, mati saat istirahat atau dijeda.")
                    .foregroundStyle(.secondary)
            }
        }
        .onChange(of: focusMinutes) { AppServices.shared.timer.refreshIfIdle() }
        .onChange(of: breakMinutes) { AppServices.shared.timer.refreshIfIdle() }
        .onChange(of: ambientSound) { AppServices.shared.updateAmbient() }
        .onChange(of: ambientVolume) { AppServices.shared.updateAmbient() }
    }
}

// MARK: - Fokus

private struct FocusSettings: View {
    @AppStorage(Preferences.guardEnabledKey) private var guardEnabled = true

    var body: some View {
        SettingsPage {
            Section {
                Toggle("Peringatkan saat membuka app pengalih", isOn: $guardEnabled)
                if guardEnabled {
                    BlockedAppsEditor()
                }
            } header: {
                Text("Penjaga fokus")
            } footer: {
                Text("Hanya aktif selama sesi fokus berjalan.")
                    .foregroundStyle(.secondary)
            }

            if guardEnabled {
                Section("Situs pengalih") {
                    BlockedSitesEditor()
                }
            }

            FocusFilterSettingsSection()
        }
    }
}

// MARK: - Notch

private struct NotchSettings: View {
    @AppStorage(Preferences.clipboardHistoryKey) private var clipboardHistory = true
    @AppStorage(Preferences.showNotchKey) private var showNotch = true
    @AppStorage(Preferences.notchPlacementKey) private var notchPlacement = NotchPlacement.automatic
    @AppStorage(Preferences.showNowPlayingKey) private var showNowPlaying = true
    @AppStorage(Preferences.chargingAlertKey) private var chargingAlert = true
    @AppStorage(Preferences.lowBatteryAlertKey) private var lowBatteryAlert = true

    var body: some View {
        SettingsPage {
            Section {
                Toggle("Tampilkan di notch", isOn: $showNotch)
                    .onChange(of: showNotch) { _, enabled in
                        AppServices.shared.notch.setEnabled(enabled)
                    }
                if showNotch {
                    Picker("Layar notch", selection: $notchPlacement) {
                        ForEach(NotchPlacement.allCases) { placement in
                            Text(placement.title).tag(placement)
                        }
                    }
                    .onChange(of: notchPlacement) {
                        AppServices.shared.notch.relayout()
                    }
                }
            } footer: {
                if showNotch {
                    Text(notchPlacement.detail + String(localized: ". Di layar tanpa notch, Fonibar menggambar notch kecil di menu bar."))
                        .foregroundStyle(.secondary)
                }
            }

            if showNotch {
                Section {
                    Toggle("Tampilkan musik & video yang diputar", isOn: $showNowPlaying)
                    if showNowPlaying {
                        Text("Animasi")
                        MediaAnimationPicker()
                        Text("Warna")
                        MediaColorPicker()
                    }
                } header: {
                    Text("Sedang diputar")
                } footer: {
                    Text("Apple Music, Spotify, dan app pemutar lain. Untuk YouTube dan situs lain di browser, judulnya tampil kalau izin Kontrol browser sudah diberikan.")
                        .foregroundStyle(.secondary)
                }

                if AppServices.shared.power.state?.percent != nil {
                    Section {
                        LabeledContent {
                            Button("Coba") { AppServices.shared.notch.flash(.charging) }
                                .disabled(!chargingAlert)
                        } label: {
                            Toggle("Tampilkan saat charger dicolok", isOn: $chargingAlert)
                        }
                        LabeledContent {
                            Button("Coba") { AppServices.shared.notch.flash(.lowBattery) }
                                .disabled(!lowBatteryAlert)
                        } label: {
                            Toggle("Peringatkan saat baterai lemah", isOn: $lowBatteryAlert)
                        }
                    } header: {
                        Text("Daya")
                    } footer: {
                        Text("Notch turun sebentar menampilkan persentase baterai dan status pengisian. Peringatan baterai lemah muncul di 20% dan 10%.")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Toggle("Simpan riwayat clipboard", isOn: $clipboardHistory)
                    .onChange(of: clipboardHistory) { _, enabled in
                        AppServices.shared.clipboard.setEnabled(enabled)
                    }
                if clipboardHistory {
                    Button("Hapus riwayat sekarang") {
                        AppServices.shared.clipboard.clear()
                    }
                }
            } header: {
                Text("Clipboard")
            } footer: {
                Text("30 salinan terakhir, hanya di memori, tidak pernah disimpan ke disk, dan hilang saat Fonibar ditutup. Isi dari pengelola sandi (1Password, Bitwarden, Passwords, dll.) dan teks yang ditandai rahasia tidak direkam.")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

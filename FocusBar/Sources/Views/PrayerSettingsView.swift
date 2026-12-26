//
//  PrayerSettingsView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct PrayerSettingsSection: View {
    @AppStorage(Preferences.prayerEnabledKey) private var enabled = false
    @AppStorage(Preferences.prayerMethodKey) private var method = PrayerMethod.kemenag.rawValue
    @AppStorage(Preferences.prayerHanafiAsrKey) private var hanafiAsr = false
    @AppStorage(Preferences.prayerReminderMinutesKey) private var reminderMinutes = 10
    @AppStorage(Preferences.prayerPauseFocusKey) private var pauseFocus = true
    @AppStorage(Preferences.prayerAlertStyleKey) private var alertStyle = PrayerAlertStyle.sky.rawValue

    @State private var location = Preferences.prayerLocation
    @State private var search = LocationSearch()
    @State private var reminded = Preferences.prayerReminderPrayers
    @State private var offsets = Preferences.prayerOffsets

    private var prayer: PrayerService { AppServices.shared.prayer }

    private func choose(_ suggestion: LocationSuggestion) {
        Task {
            guard let picked = await search.resolve(suggestion) else { return }
            Preferences.prayerLocation = picked
            location = picked
            search.query = ""
        }
    }

    var body: some View {
        Section {
            Toggle("Aktifkan pengingat shalat", isOn: $enabled)
            LabeledContent("Lokasi") {
                if let location {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(location.name)
                        Text(location.detail ?? String(format: "%.3f, %.3f", location.latitude, location.longitude))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Belum dipilih").foregroundStyle(.secondary)
                }
            }
            TextField("Cari lokasi", text: $search.query, prompt: Text("Ketik kota atau kecamatan, misalnya Ciputat"))
            ForEach(search.suggestions) { suggestion in
                Button {
                    choose(suggestion)
                } label: {
                    HStack {
                        Image(systemName: "mappin.and.ellipse")
                            .foregroundStyle(.secondary)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(suggestion.title).foregroundStyle(.primary)
                            if !suggestion.subtitle.isEmpty {
                                Text(suggestion.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(search.isResolving)
            }
            if search.isResolving {
                ProgressView().controlSize(.small)
            }
            if search.isOffline {
                HStack(spacing: 10) {
                    Image(systemName: "wifi.slash")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tidak terhubung ke internet")
                        Text("Pencarian lokasi butuh internet. Jadwal yang sudah tersimpan tetap jalan offline.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Buka Wi‑Fi") {
                        NSWorkspace.shared.open(LocationSearch.wifiSettingsURL)
                    }
                }
            } else if let error = search.error {
                Text(error).font(.caption).foregroundStyle(.red)
            }
        } footer: {
            Text("Cari lokasi terdekat denganmu; jangan pakai kota lain lalu dikonversi, selisihnya bisa beberapa menit. Pencarian butuh internet, jadwal dihitung offline dari koordinatnya.")
                .foregroundStyle(.secondary)
        }

        if enabled, prayer.location != nil {
            Section("Jadwal hari ini") {
                ForEach(prayer.today) { time in
                    LabeledContent {
                        Text(time.date, format: .dateTime.hour().minute())
                            .monospacedDigit()
                            .fontWeight(time.id == prayer.next?.id ? .semibold : .regular)
                    } label: {
                        Label(time.name.title, systemImage: time.name.symbol)
                            .foregroundStyle(time.name.isPrayer ? .primary : .secondary)
                    }
                }
                if let location = prayer.location {
                    LabeledContent("Arah kiblat") {
                        Text("\(Int(PrayerCalculator.qibla(for: location).rounded()))° dari utara")
                            .monospacedDigit()
                    }
                }
            }
        }

        Section("Pengingat") {
            Picker("Ingatkan sebelumnya", selection: $reminderMinutes) {
                Text("Tidak").tag(0)
                ForEach([5, 10, 15, 20, 30], id: \.self) { Text("\($0) menit").tag($0) }
            }
            ForEach(PrayerName.prayers, id: \.self) { name in
                Toggle(name.title, isOn: Binding(
                    get: { reminded.contains(name) },
                    set: { on in
                        if on { reminded.insert(name) } else { reminded.remove(name) }
                        Preferences.prayerReminderPrayers = reminded
                    }
                ))
            }
            Toggle("Jeda sesi fokus saat masuk waktu shalat", isOn: $pauseFocus)
            Picker("Tampilan di notch", selection: $alertStyle) {
                ForEach(PrayerAlertStyle.allCases) { Text($0.title).tag($0.rawValue) }
            }
            LabeledContent("Coba tampilan") {
                HStack {
                    Button("Menjelang waktu") { AppServices.shared.previewPrayer(arrived: false) }
                    Button("Masuk waktu") { AppServices.shared.previewPrayer(arrived: true) }
                }
            }
        }

        Section {
            Picker("Metode", selection: $method) {
                ForEach(PrayerMethod.allCases) { Text($0.title).tag($0.rawValue) }
            }
            Picker("Ashar", selection: $hanafiAsr) {
                Text("Syafi'i, Maliki, Hanbali").tag(false)
                Text("Hanafi").tag(true)
            }
        } header: {
            Text("Perhitungan")
        } footer: {
            Text("Kemenag: Subuh −20°, Isya −18°, ihtiyat 2 menit. Sudah dicocokkan dengan jadwal resmi Kemenag Jakarta 2026: selisih paling banyak 1 menit.")
                .foregroundStyle(.secondary)
        }

        Section {
            ForEach(PrayerName.allCases, id: \.self) { name in
                LabeledContent(name.title) {
                    HStack(spacing: 8) {
                        Text(offsetText(offsets[name] ?? 0))
                            .monospacedDigit()
                            .foregroundStyle((offsets[name] ?? 0) == 0 ? .secondary : .primary)
                        Stepper(name.title, value: Binding(
                            get: { offsets[name] ?? 0 },
                            set: { offsets[name] = $0 == 0 ? nil : $0; Preferences.prayerOffsets = offsets }
                        ), in: -15...15)
                        .labelsHidden()
                    }
                }
            }
        } header: {
            Text("Koreksi menit")
        } footer: {
            Text("Untuk menyamakan dengan jadwal masjid setempat.")
                .foregroundStyle(.secondary)
        }
        .onChange(of: enabled) { prayer.refresh() }
        .onChange(of: method) { prayer.refresh() }
        .onChange(of: hanafiAsr) { prayer.refresh() }
        .onChange(of: location) { prayer.refresh() }
        .onChange(of: offsets) { prayer.refresh() }
    }

    private func offsetText(_ minutes: Int) -> String {
        minutes == 0 ? "0" : (minutes > 0 ? "+\(minutes)" : "\(minutes)") + " mnt"
    }
}

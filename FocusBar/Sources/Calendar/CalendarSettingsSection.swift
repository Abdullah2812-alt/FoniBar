//
//  CalendarSettingsSection.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct CalendarSettingsSection: View {
    @AppStorage(Preferences.calendarEnabledKey) private var enabled = false
    @AppStorage(Preferences.meetingReminderMinutesKey) private var reminderMinutes = 5
    @AppStorage(Preferences.fitFocusToMeetingsKey) private var fitFocus = true
    @State private var selectedIDs = Set(Preferences.calendarIDs)

    private var calendar: CalendarService { AppServices.shared.calendar }

    var body: some View {
        Section {
            Toggle("Tampilkan meeting dari Kalender", isOn: $enabled)
                .onChange(of: enabled) { _, isOn in
                    Task {
                        if isOn && calendar.access == .notDetermined {
                            await calendar.requestAccess()
                        }
                        calendar.refresh()
                    }
                }

            if enabled {
                switch calendar.access {
                case .notDetermined:
                    Button("Izinkan akses Kalender") {
                        Task { await calendar.requestAccess() }
                    }
                case .denied:
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Akses Kalender ditolak", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("Nyalakan Fonibar di System Settings → Privacy & Security → Calendars.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Buka Pengaturan Kalender") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                case .granted:
                    grantedControls
                }
            }
        } header: {
            Text("Kalender")
        } footer: {
            Text("Memakai akun yang sudah ada di app Kalender: iCloud, Google, Exchange, dll.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var grantedControls: some View {
        Picker("Ingatkan sebelum meeting", selection: $reminderMinutes) {
            Text("Mati").tag(0)
            Text("1 menit").tag(1)
            Text("5 menit").tag(5)
            Text("10 menit").tag(10)
            Text("15 menit").tag(15)
        }
        Toggle("Pendekkan sesi fokus agar selesai sebelum meeting", isOn: $fitFocus)

        if let meeting = calendar.highlighted {
            LabeledContent("Berikutnya") {
                Text("\(meeting.title) · \(meeting.relativeText)")
                    .lineLimit(1)
            }
        }

        DisclosureGroup("Kalender yang dipakai (\(selectedIDs.isEmpty ? String(localized: "semua") : "\(selectedIDs.count)"))") {
            ForEach(calendar.calendars, id: \.calendarIdentifier) { item in
                Toggle(isOn: binding(for: item.calendarIdentifier)) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color(cgColor: item.cgColor))
                            .frame(width: 8, height: 8)
                        Text(item.title)
                        Text(item.source.title)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    /// Set kosong berarti "semua". Mematikan satu kalender dari kondisi "semua"
    /// mengubahnya jadi daftar eksplisit tanpa kalender itu.
    private func binding(for id: String) -> Binding<Bool> {
        Binding(
            get: { selectedIDs.isEmpty || selectedIDs.contains(id) },
            set: { isOn in
                var ids = selectedIDs.isEmpty
                    ? Set(calendar.calendars.map(\.calendarIdentifier))
                    : selectedIDs
                if isOn { ids.insert(id) } else { ids.remove(id) }
                if ids.count == calendar.calendars.count { ids = [] }
                selectedIDs = ids
                Preferences.calendarIDs = Array(ids)
                calendar.refresh()
            }
        )
    }
}

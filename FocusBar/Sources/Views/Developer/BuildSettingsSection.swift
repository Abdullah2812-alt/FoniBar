//
//  BuildSettingsSection.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct BuildSettingsSection: View {
    @AppStorage(Preferences.buildAlertsKey) private var buildAlerts = true
    @AppStorage(Preferences.buildAlertMinSecondsKey) private var minSeconds = 20

    var body: some View {
        Section {
            Toggle("Beri tahu saat build Xcode selesai", isOn: $buildAlerts)
            Picker("Untuk build minimal", selection: $minSeconds) {
                Text("Semua build").tag(0)
                Text("10 detik").tag(10)
                Text("20 detik").tag(20)
                Text("30 detik").tag(30)
                Text("1 menit").tag(60)
            }
            .disabled(!buildAlerts)
        } header: {
            Text("Build Xcode")
        } footer: {
            Text("Hanya saat Xcode tidak sedang di depan. Build yang gagal selalu diberitahukan.")
                .foregroundStyle(.secondary)
        }
    }
}

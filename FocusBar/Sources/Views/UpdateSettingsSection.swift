//
//  UpdateSettingsSection.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct UpdateSettingsSection: View {
    @AppStorage(Preferences.checkForUpdatesKey) private var checkForUpdates = true
    private var updates: UpdateChecker { AppServices.shared.updates }

    var body: some View {
        Section {
            Toggle("Cek pembaruan otomatis", isOn: $checkForUpdates)
            LabeledContent("Versi \(UpdateChecker.installedVersion)") {
                HStack(spacing: 10) {
                    statusView
                    Button("Cek sekarang") {
                        Task { await updates.check(manual: true) }
                    }
                    .disabled(updates.status == .checking)
                }
            }
            if case .available(let release) = updates.status {
                HStack {
                    Label("Fonibar \(release.version) tersedia", systemImage: "arrow.down.circle.fill")
                        .foregroundStyle(Color.accentColor)
                    Spacer()
                    Button("Catatan rilis") { NSWorkspace.shared.open(release.page) }
                    Button("Unduh") { updates.download(release) }
                        .buttonStyle(.borderedProminent)
                }
            }
        } header: {
            Text("Pembaruan")
        } footer: {
            Text("Dicek sehari sekali ke halaman rilis GitHub. Tidak ada data pribadi yang dikirim.")
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var statusView: some View {
        switch updates.status {
        case .idle:
            EmptyView()
        case .checking:
            ProgressView().controlSize(.small)
        case .upToDate:
            Label("Sudah versi terbaru", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.callout)
        case .available:
            EmptyView()
        case .failed:
            Label("Gagal mengecek", systemImage: "wifi.exclamationmark")
                .foregroundStyle(.orange)
                .font(.callout)
                .help("Periksa koneksi internet, lalu coba lagi.")
        }
    }
}

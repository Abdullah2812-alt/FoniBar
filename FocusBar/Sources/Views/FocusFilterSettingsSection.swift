//
//  FocusFilterSettingsSection.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct FocusFilterSettingsSection: View {
    private var state: FocusFilterState { AppServices.shared.focusFilter }

    var body: some View {
        Section {
            LabeledContent("Status") {
                if state.isActive {
                    Label(state.config.summary, systemImage: "moon.fill")
                        .foregroundStyle(.indigo)
                } else {
                    Text("Tidak ada Focus yang memakai Fonibar")
                        .foregroundStyle(.secondary)
                }
            }
            Button("Buka pengaturan Focus…") {
                if let url = URL(string: "x-apple.systempreferences:com.apple.Focus-Settings.extension") {
                    NSWorkspace.shared.open(url)
                }
            }
        } header: {
            Text("Focus macOS")
        } footer: {
            Text("Pilih sebuah Focus (misalnya Kerja) → Focus Filters → Tambah Filter → Fonibar. Saat Focus itu menyala, Fonibar bisa memulai sesi fokus dan mengatur penjaga fokus serta suara latar; saat mati, semuanya kembali ke pengaturan di atas.")
                .foregroundStyle(.secondary)
        }
    }
}

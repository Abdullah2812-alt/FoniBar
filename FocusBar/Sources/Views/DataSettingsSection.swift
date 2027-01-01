//
//  DataSettingsSection.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DataSettingsSection: View {
    @AppStorage(Preferences.autoBackupKey) private var autoBackup = true
    @State private var message: (text: String, isError: Bool)?
    @State private var latestBackup: URL?

    private var context: ModelContext { AppServices.shared.container.mainContext }

    var body: some View {
        Section {
            Toggle("Cadangan otomatis harian", isOn: $autoBackup)
            LabeledContent("Cadangan terakhir") {
                if let latestBackup {
                    Button(latestBackup.deletingPathExtension().lastPathComponent) {
                        NSWorkspace.shared.activateFileViewerSelecting([latestBackup])
                    }
                    .buttonStyle(.link)
                } else {
                    Text("Belum ada").foregroundStyle(.secondary)
                }
            }

            HStack {
                Button("Ekspor JSON…", action: exportJSON)
                Button("Ekspor sesi CSV…", action: exportCSV)
                Spacer()
                Button("Impor…", action: importJSON)
            }

            if let message {
                Label(message.text, systemImage: message.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(message.isError ? .orange : .green)
            }
        } header: {
            Text("Data")
        } footer: {
            Text("7 cadangan harian terakhir disimpan di Application Support/FocusBar/Backups. Impor menggabungkan data; yang sudah ada tidak diduplikasi.")
                .foregroundStyle(.secondary)
        }
        .onAppear { latestBackup = BackupService.backups().first }
    }

    // MARK: - Aksi

    private func exportJSON() {
        save(name: "Fonibar \(Date.now.formatted(.iso8601.year().month().day())).json", type: .json) {
            try BackupService.encode(BackupService.snapshot(of: context))
        }
    }

    private func exportCSV() {
        save(name: String(localized: "Sesi Fonibar.csv"), type: .commaSeparatedText) {
            let sessions = try BackupService.snapshot(of: context).sessions
            return Data(BackupService.sessionsCSV(sessions).utf8)
        }
    }

    private func save(name: String, type: UTType, data: () throws -> Data) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = name
        panel.allowedContentTypes = [type]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try data().write(to: url, options: .atomic)
            message = (String(localized: "Disimpan ke \(url.lastPathComponent)"), false)
        } catch {
            message = (error.localizedDescription, true)
        }
    }

    private func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.directoryURL = BackupService.folder
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let file = try BackupService.decode(Data(contentsOf: url))
            let summary = try BackupService.merge(file, into: context)
            message = (summary.text, false)
        } catch let error as DecodingError {
            message = (String(localized: "Bukan file cadangan Fonibar yang valid (\(error.localizedDescription))"), true)
        } catch {
            message = (error.localizedDescription, true)
        }
    }
}

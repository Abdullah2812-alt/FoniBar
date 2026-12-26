//
//  SimulatorInspector.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct SimulatorInspector: View {
    let device: SimDevice
    private var service: SimulatorService { AppServices.shared.simulators }

    @State private var isWorking = false
    @State private var isDark = false
    @State private var urlText = ""
    @State private var apps: [SimApp] = []
    @State private var pushTarget: SimApp?
    @State private var confirmErase = false
    @State private var confirmDelete = false

    private var isRecording: Bool { service.recordingUDID == device.udid }

    var body: some View {
        Form {
            header

            if let error = service.lastError {
                Section {
                    HStack(alignment: .top) {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .textSelection(.enabled)
                        Spacer()
                        Button("Tutup", systemImage: "xmark") { service.clearError() }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                    }
                }
            }

            if device.isAvailable {
                powerSection
            }

            if device.isBooted {
                appearanceSection
                captureSection
                urlSection
                appsSection
            }

            advancedSection
        }
        .formStyle(.grouped)
        .disabled(isWorking)
        .task(id: device.isBooted) {
            guard device.isBooted else {
                apps = []
                return
            }
            isDark = await service.isDarkMode(device)
            apps = await service.apps(on: device)
        }
        .sheet(item: $pushTarget) { app in
            PushComposer(app: app, device: device)
        }
        .confirmationDialog("Erase \(device.name)?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Erase", role: .destructive) { perform { await service.erase(device) } }
            Button("Batal", role: .cancel) {}
        } message: {
            Text("Semua app, data, dan pengaturan di simulator ini dihapus, seperti iPhone baru. Simulator dimatikan dulu kalau sedang menyala.")
        }
        .confirmationDialog("Hapus \(device.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Hapus permanen", role: .destructive) { perform { await service.delete(device) } }
            Button("Batal", role: .cancel) {}
        } message: {
            Text("Simulator beserta semua datanya dihapus dan tidak bisa dipulihkan. Kamu bisa membuat ulang dari Xcode.")
        }
    }

    // MARK: - Bagian

    private var header: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: device.symbol)
                    .font(.system(size: 32))
                    .frame(width: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(device.name)
                        .font(.headline)
                    Text(device.runtimeName)
                        .foregroundStyle(.secondary)
                    Label(device.isBooted ? "Menyala" : (device.isAvailable ? "Mati" : "Tidak tersedia"),
                          systemImage: "circle.fill")
                        .font(.caption)
                        .foregroundStyle(device.isBooted ? .green : .secondary)
                }
            }
            LabeledContent("UDID") {
                HStack(spacing: 4) {
                    Text(device.udid)
                        .font(.caption.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    Button("Salin", systemImage: "doc.on.doc") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(device.udid, forType: .string)
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                }
            }
        }
    }

    private var powerSection: some View {
        Section {
            if device.isBooted {
                HStack {
                    Button("Tampilkan di Simulator", systemImage: "macwindow") {
                        perform { await service.showInSimulatorApp(device) }
                    }
                    Spacer()
                    Button("Matikan", systemImage: "power") {
                        perform { await service.shutdown(device) }
                    }
                }
            } else {
                Button("Nyalakan", systemImage: "power") {
                    perform { await service.boot(device) }
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private var appearanceSection: some View {
        Section("Tampilan") {
            Picker("Mode", selection: $isDark) {
                Label("Light", systemImage: "sun.max").tag(false)
                Label("Dark", systemImage: "moon").tag(true)
            }
            .pickerStyle(.segmented)
            .onChange(of: isDark) { _, dark in
                perform { await service.setDarkMode(dark, on: device) }
            }

            HStack {
                Button("Status bar 9:41", systemImage: "iphone.gen3") {
                    perform { await service.applyScreenshotStatusBar(device) }
                }
                .help("Jam 9:41, sinyal dan baterai penuh, untuk screenshot App Store")
                Spacer()
                Button("Reset") {
                    perform { await service.clearStatusBar(device) }
                }
            }
        }
    }

    private var captureSection: some View {
        Section("Tangkap layar") {
            HStack {
                Button("Screenshot", systemImage: "camera") {
                    perform { await service.screenshot(device) }
                }
                Spacer()
                if isRecording {
                    Button("Stop rekam", systemImage: "stop.circle.fill") {
                        perform { await service.stopRecording() }
                    }
                    .foregroundStyle(.red)
                } else {
                    Button("Rekam video", systemImage: "record.circle") {
                        service.startRecording(device)
                    }
                    .disabled(service.recordingUDID != nil)
                }
            }
            Text("Disimpan ke Desktop.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var urlSection: some View {
        Section("Buka URL / deep link") {
            HStack {
                TextField("myapp://profile/42", text: $urlText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(openURL)
                Button("Buka", action: openURL)
                    .disabled(urlText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var appsSection: some View {
        Section("App terpasang (\(apps.count))") {
            if apps.isEmpty {
                Text("Belum ada app yang kamu pasang di simulator ini.")
                    .foregroundStyle(.secondary)
            }
            ForEach(apps) { app in
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(app.name)
                        Text(app.bundleID)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Menu {
                        Button("Jalankan", systemImage: "play") {
                            perform { await service.launch(app, on: device) }
                        }
                        Button("Buka folder data", systemImage: "folder") {
                            perform { await service.openDataContainer(app, on: device) }
                        }
                        Button("Kirim push notification…", systemImage: "bell.badge") {
                            pushTarget = app
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
            }
        }
    }

    private var advancedSection: some View {
        Section("Lanjutan") {
            if device.dataPath != nil {
                Button("Buka folder simulator", systemImage: "folder") {
                    service.openDeviceFolder(device)
                }
            }
            if device.isAvailable {
                Button("Erase semua isi…", systemImage: "arrow.counterclockwise") {
                    confirmErase = true
                }
            }
            Button("Hapus simulator…", systemImage: "trash", role: .destructive) {
                confirmDelete = true
            }
        }
    }

    // MARK: - Helper

    private func openURL() {
        let text = urlText
        perform { await service.openURL(text, on: device) }
    }

    private func perform(_ action: @escaping () async -> Void) {
        isWorking = true
        Task {
            await action()
            isWorking = false
        }
    }
}

private struct PushComposer: View {
    let app: SimApp
    let device: SimDevice
    @Environment(\.dismiss) private var dismiss
    @State private var payload = """
    {
      "aps": {
        "alert": {
          "title": "Halo dari Fonibar",
          "body": "Ini push notification uji coba."
        },
        "badge": 1,
        "sound": "default"
      }
    }
    """
    @State private var isSending = false
    @State private var error: String?

    private var service: SimulatorService { AppServices.shared.simulators }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Push ke \(app.name)")
                .font(.headline)
            Text(app.bundleID)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)

            TextEditor(text: $payload)
                .font(.system(.body, design: .monospaced))
                .frame(minHeight: 220)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))

            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }

            HStack {
                Text("App harus sudah meminta izin notifikasi.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Batal") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Kirim") {
                    isSending = true
                    Task {
                        let sent = await service.push(payload, to: app, on: device)
                        isSending = false
                        if sent {
                            dismiss()
                        } else {
                            error = service.lastError
                        }
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isSending)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}

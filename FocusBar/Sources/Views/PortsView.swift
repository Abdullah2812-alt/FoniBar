//
//  PortsView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct PortsView: View {
    private var monitor: PortMonitor { AppServices.shared.ports }
    @State private var showAll = false
    @State private var search = ""
    @State private var selection: ListeningPort.ID?
    @State private var pendingStop: ListeningPort?
    @State private var stopError: String?

    private var rows: [ListeningPort] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return monitor.ports.filter { port in
            (showAll || port.kind == .devServer || port.kind == .database || port.note != nil)
            && (query.isEmpty
                || String(port.port).hasPrefix(query)
                || port.displayName.lowercased().contains(query)
                || (port.directory?.path.lowercased().contains(query) ?? false))
        }
    }

    private var selected: ListeningPort? { rows.first { $0.id == selection } }

    var body: some View {
        Table(rows, selection: $selection) {
            TableColumn("Port") { port in
                Text(String(port.port))
                    .font(.body.monospacedDigit().weight(.semibold))
            }
            .width(min: 50, ideal: 60, max: 70)
            TableColumn("Proses") { port in
                HStack(spacing: 8) {
                    Image(systemName: port.kind.symbol)
                        .frame(width: 18)
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(port.displayName).lineLimit(1)
                        if let note = port.note {
                            Text(note)
                                .font(.caption)
                                .foregroundStyle(.orange)
                                .lineLimit(2)
                        }
                    }
                }
                .help(port.commandLine ?? port.command)
            }
            .width(min: 160, ideal: 260)
            TableColumn("PID") { Text(String($0.pid)).monospacedDigit().foregroundStyle(.secondary) }
                .width(min: 44, ideal: 56, max: 70)
            TableColumn("Folder") { port in
                Text(port.directory.map { ($0.path as NSString).abbreviatingWithTildeInPath } ?? "—")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            .width(min: 100, ideal: 200)
            TableColumn("Akses") { port in
                Label(port.isLocalOnly ? "Lokal" : "Jaringan", systemImage: port.isLocalOnly ? "lock" : "network")
                    .font(.callout)
                    .foregroundStyle(port.isLocalOnly ? Color.secondary : Color.orange)
                    .help(port.isLocalOnly
                          ? "Hanya bisa diakses dari Mac ini."
                          : "Bisa diakses perangkat lain di jaringan yang sama (berguna untuk tes di HP).")
            }
            .width(min: 80, ideal: 96)
            TableColumn("") { port in
                HStack(spacing: 6) {
                    Button("Buka") { monitor.openInBrowser(port) }
                        .controlSize(.small)
                    // Proses sistem dijalankan ulang macOS; menghentikannya tidak berguna.
                    if port.kind != .system {
                        Button("Hentikan", systemImage: "stop.fill") { pendingStop = port }
                            .labelStyle(.iconOnly)
                            .controlSize(.small)
                            .help("Hentikan proses")
                    }
                }
            }
            .width(96)
        }
        .contextMenu(forSelectionType: ListeningPort.ID.self) { ids in
            if let port = rows.first(where: { ids.contains($0.id) }) { menu(for: port) }
        } primaryAction: { ids in
            if let port = rows.first(where: { ids.contains($0.id) }) { monitor.openInBrowser(port) }
        }
        .overlay {
            if !monitor.hasLoaded {
                ProgressView()
            } else if let error = monitor.lastError {
                ContentUnavailableView("Gagal memindai port", systemImage: "exclamationmark.triangle", description: Text(error))
            } else if rows.isEmpty {
                ContentUnavailableView(
                    search.isEmpty ? "Tidak ada dev server" : "Tidak ada yang cocok",
                    systemImage: "server.rack",
                    description: Text(search.isEmpty && !showAll ? "Jalankan npm run dev, flutter run -d web, rails s, dan sejenisnya; port-nya muncul di sini. Pilih \"Semua\" untuk melihat port aplikasi lain." : "")
                )
            }
        }
        .navigationTitle("Port")
        .navigationSubtitle(monitor.hasLoaded ? "\(rows.count) dari \(monitor.ports.count) port" : "")
        .searchable(text: $search, prompt: String(localized: "Port, proses, atau folder"))
        .toolbar {
            Picker("Tampilkan", selection: $showAll) {
                Text("Dev & database").tag(false)
                Text("Semua").tag(true)
            }
            .pickerStyle(.segmented)
            Button("Muat ulang", systemImage: "arrow.clockwise") { Task { await monitor.load() } }
                .disabled(monitor.isLoading)
        }
        // Pindai ulang berkala selama halaman terbuka: dev server sering dinyalakan/dimatikan.
        .task {
            while !Task.isCancelled {
                await monitor.load()
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .confirmationDialog(stopTitle, isPresented: Binding(get: { pendingStop != nil }, set: { if !$0 { pendingStop = nil } }), presenting: pendingStop) { port in
            Button("Hentikan", role: .destructive) { stop(port, force: false) }
            Button("Paksa hentikan (SIGKILL)", role: .destructive) { stop(port, force: true) }
            Button("Batal", role: .cancel) {}
        } message: { port in
            Text("\(port.commandLine ?? port.command)\n\nPerubahan yang belum disimpan di proses ini bisa hilang.")
        }
        .alert("Tidak bisa menghentikan", isPresented: Binding(get: { stopError != nil }, set: { if !$0 { stopError = nil } })) {
            Button("OK") {}
        } message: {
            Text(stopError ?? "")
        }
    }

    private var stopTitle: String {
        guard let port = pendingStop else { return "" }
        return String(localized: "Hentikan \(port.displayName) di port \(port.port)?")
    }

    private func stop(_ port: ListeningPort, force: Bool) {
        Task {
            stopError = await monitor.stop(port, force: force)
            // SIGTERM diabaikan? Tawarkan paksa.
            if stopError == nil, !force, monitor.isRunning(port) {
                stopError = String(localized: "\(port.displayName) belum berhenti. Coba \"Paksa hentikan\".")
            }
        }
    }

    @ViewBuilder
    private func menu(for port: ListeningPort) -> some View {
        Button("Buka di browser") { monitor.openInBrowser(port) }
        Button("Salin URL") { monitor.copyURL(port) }
        if port.directory != nil {
            Button("Tampilkan folder di Finder") { monitor.revealDirectory(port) }
        }
        if let line = port.commandLine {
            Button("Salin perintah") { AppServices.shared.clipboard.copyText(line) }
        }
        if port.kind != .system {
            Divider()
            Button("Hentikan…", role: .destructive) { pendingStop = port }
        }
    }
}

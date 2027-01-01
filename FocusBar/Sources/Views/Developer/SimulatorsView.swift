//
//  SimulatorsView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct SimulatorsView: View {
    private var service: SimulatorService { AppServices.shared.simulators }

    @State private var selectedID: String?
    @State private var showUnavailable = false
    @State private var showInspector = true
    @State private var search = ""
    @State private var confirmDeleteUnavailable = false

    private var selected: SimDevice? {
        service.devices.first { $0.udid == selectedID }
    }

    private var visibleDevices: [SimDevice] {
        service.devices.filter { device in
            (showUnavailable || device.isAvailable)
                && (search.isEmpty
                    || device.name.localizedCaseInsensitiveContains(search)
                    || device.runtimeName.localizedCaseInsensitiveContains(search))
        }
    }

    /// Dikelompokkan per runtime, versi terbaru di atas; yang menyala selalu paling atas.
    private var groups: [(runtime: String, devices: [SimDevice])] {
        let booted = visibleDevices.filter(\.isBooted)
        var result: [(String, [SimDevice])] = booted.isEmpty ? [] : [("Menyala", booted)]
        let byRuntime = Dictionary(grouping: visibleDevices.filter { !$0.isBooted }, by: \.runtimeName)
        for runtime in byRuntime.keys.sorted(by: { $0.localizedStandardCompare($1) == .orderedDescending }) {
            let devices = byRuntime[runtime, default: []].sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            result.append((runtime, devices))
        }
        return result
    }

    private var unavailableCount: Int {
        service.devices.filter { !$0.isAvailable }.count
    }

    var body: some View {
        List(selection: $selectedID) {
            ForEach(groups, id: \.runtime) { group in
                Section(group.runtime) {
                    ForEach(group.devices) { device in
                        SimulatorRow(device: device)
                            .tag(device.udid)
                    }
                }
            }
        }
        .searchable(text: $search, prompt: String(localized: "Cari simulator atau versi iOS"))
        .navigationTitle("Simulator")
        .navigationSubtitle("\(service.devices.filter(\.isAvailable).count) tersedia · \(service.devices.filter(\.isBooted).count) menyala")
        .toolbar {
            ToolbarItemGroup {
                Toggle(isOn: $showUnavailable) {
                    Label("Tampilkan yang tidak tersedia (\(unavailableCount))", systemImage: "eye.slash")
                }
                if unavailableCount > 0 {
                    Button("Hapus yang tidak tersedia", systemImage: "trash.slash") {
                        confirmDeleteUnavailable = true
                    }
                }
                Button("Muat ulang", systemImage: "arrow.clockwise") {
                    Task { await service.refresh() }
                }
                Button("Inspector", systemImage: "sidebar.trailing") {
                    showInspector.toggle()
                }
            }
        }
        .inspector(isPresented: $showInspector) {
            Group {
                if let selected {
                    SimulatorInspector(device: selected)
                        .id(selected.udid)
                } else {
                    ContentUnavailableView("Pilih simulator", systemImage: "iphone",
                                           description: Text("Klik salah satu simulator untuk melihat aksinya."))
                }
            }
            .inspectorColumnWidth(min: 300, ideal: 340, max: 420)
        }
        .confirmationDialog("Hapus \(unavailableCount) simulator yang tidak tersedia?",
                            isPresented: $confirmDeleteUnavailable, titleVisibility: .visible) {
            Button("Hapus", role: .destructive) {
                Task { await service.deleteUnavailable() }
            }
            Button("Batal", role: .cancel) {}
        } message: {
            Text("Runtime simulator ini sudah tidak terpasang, jadi tidak bisa dijalankan lagi. Penghapusan permanen.")
        }
        .task {
            // Status simulator bisa berubah dari luar (Xcode, app Simulator).
            while !Task.isCancelled {
                await service.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
}

private struct SimulatorRow: View {
    let device: SimDevice

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: device.symbol)
                .frame(width: 18)
                .foregroundStyle(device.isAvailable ? .primary : .tertiary)
            VStack(alignment: .leading, spacing: 1) {
                Text(device.name)
                    .foregroundStyle(device.isAvailable ? .primary : .secondary)
                if !device.isAvailable {
                    Text("Runtime tidak tersedia")
                        .font(.caption)
                        .foregroundStyle(.orange)
                } else if let lastUsed = device.lastUsedAt {
                    Text("Dipakai \(lastUsed.formatted(.relative(presentation: .named)))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let size = device.dataSize {
                Text(size.formatted(.byteCount(style: .file)))
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Circle()
                .fill(device.isBooted ? Color.green : Color.secondary.opacity(0.3))
                .frame(width: 8, height: 8)
                .help(device.isBooted ? "Menyala" : "Mati")
        }
        .padding(.vertical, 2)
    }
}

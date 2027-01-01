//
//  ProfilesView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftUI

struct ProfilesView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "Semua"
        case valid = "Aktif"
        case expiring = "Segera habis"
        case removable = "Bisa dibuang"

        var title: String {
            switch self {
            case .all: String(localized: "Semua")
            case .valid: String(localized: "Aktif")
            case .expiring: String(localized: "Segera habis")
            case .removable: String(localized: "Bisa dibuang")
            }
        }
        var id: Self { self }
    }

    private var library: ProfileLibrary { AppServices.shared.profiles }
    @State private var filter = Filter.all
    @State private var search = ""
    @State private var selection: ProvisioningProfile.ID?
    @State private var sortOrder = [KeyPathComparator(\ProvisioningProfile.expires, order: .reverse)]
    @State private var showInspector = true
    @State private var pendingTrash: [ProvisioningProfile] = []
    @State private var message: String?

    private var rows: [ProvisioningProfile] {
        let now = Date.now
        let query = search.trimmingCharacters(in: .whitespaces)
        return library.profiles
            .filter { profile in
                switch filter {
                case .all: true
                case .valid: profile.status(now: now) != .expired
                case .expiring: profile.status(now: now) == .expiringSoon
                case .removable: profile.status(now: now) == .expired || library.superseded.contains(profile.id)
                }
            }
            .filter { profile in
                query.isEmpty || [profile.name, profile.bundleID, profile.teamName, profile.uuid, profile.appIDName]
                    .contains { $0.localizedCaseInsensitiveContains(query) }
            }
            .sorted(using: sortOrder)
    }

    private var selected: ProvisioningProfile? {
        library.profiles.first { $0.id == selection }
    }

    var body: some View {
        // Panel detail biasa, bukan `.inspector`: inspector di dalam NavigationSplitView
        // membuat AppKit masuk loop layout ("Update Constraints in Window pass") dan crash.
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                header
                Divider()
                table
            }
            if showInspector {
                Divider()
                Group {
                    if let selected {
                        ProfileDetail(profile: selected, isSuperseded: library.superseded.contains(selected.id))
                    } else {
                        ContentUnavailableView("Pilih profil", systemImage: "checkmark.seal",
                                               description: Text("Detail entitlement, perangkat, dan sertifikat muncul di sini."))
                    }
                }
                .frame(width: 290)
                .frame(maxHeight: .infinity)
            }
        }
        .navigationTitle("Provisioning Profile")
        .searchable(text: $search, prompt: String(localized: "Nama, bundle ID, tim, UUID"))
        .toolbar {
            ToolbarItem {
                Button("Muat ulang", systemImage: "arrow.clockwise") { Task { await library.load() } }
                    .disabled(library.isLoading)
            }
            ToolbarItem {
                Button("Detail", systemImage: "sidebar.trailing") { showInspector.toggle() }
            }
        }
        .confirmationDialog(trashTitle, isPresented: Binding(
            get: { !pendingTrash.isEmpty },
            set: { if !$0 { pendingTrash = [] } }
        )) {
            Button("Pindahkan ke Tempat Sampah", role: .destructive) {
                let items = pendingTrash
                Task {
                    let moved = await library.moveToTrash(items)
                    message = String(localized: "\(moved) profil dipindahkan ke Tempat Sampah")
                    if selected == nil { selection = nil }
                }
            }
        } message: {
            Text("File bisa dikembalikan dari Tempat Sampah. Xcode akan mengunduh ulang profil yang masih dibutuhkan.")
        }
        .task {
            if !library.hasLoaded { await library.load() }
        }
    }

    private var trashTitle: String {
        pendingTrash.count == 1 ? String(localized: "Pindahkan \"\(pendingTrash[0].name)\" ke Tempat Sampah?")
            : String(localized: "Pindahkan \(pendingTrash.count) profil ke Tempat Sampah?")
    }

    private var header: some View {
        HStack(spacing: 12) {
            Picker("Filter", selection: $filter) {
                ForEach(Filter.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            Text(summary)
                .font(.callout)
                .foregroundStyle(.secondary)
            if let message {
                Text(message).font(.callout).foregroundStyle(.green)
            }
            Spacer()
            let removable = library.removable()
            if !removable.isEmpty {
                Button("Buang \(removable.count) yang tidak terpakai", systemImage: "trash") {
                    pendingTrash = removable
                }
                .help("Profil kedaluwarsa dan profil lama yang sudah digantikan versi baru")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private var summary: String {
        if library.isLoading && !library.hasLoaded { return String(localized: "Membaca profil…") }
        let expired = library.expired().count
        var parts = [String(localized: "\(library.profiles.count) profil")]
        if expired > 0 { parts.append(String(localized: "\(expired) kedaluwarsa")) }
        if !library.superseded.isEmpty { parts.append(String(localized: "\(library.superseded.count) versi lama")) }
        return parts.joined(separator: " · ")
    }

    private var table: some View {
        Table(rows, selection: $selection, sortOrder: $sortOrder) {
            TableColumn("Nama", value: \.name) { profile in
                HStack(spacing: 6) {
                    Image(systemName: profile.status().symbol)
                        .foregroundStyle(profile.status().color)
                    Text(profile.name).lineLimit(1)
                    if library.superseded.contains(profile.id) {
                        Text("lama")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .background(.quaternary, in: Capsule())
                            .help("Sudah ada profil lebih baru dengan nama dan bundle ID yang sama")
                    }
                }
            }
            .width(min: 180, ideal: 260)
            TableColumn("Bundle ID", value: \.bundleID) { Text($0.bundleID).font(.callout.monospaced()).lineLimit(1) }
                .width(min: 140, ideal: 200)
            TableColumn("Tim", value: \.teamName) { Text($0.teamName).lineLimit(1) }
                .width(min: 90, ideal: 140)
            TableColumn("Jenis", value: \.kind.rawValue)
                .width(min: 80, ideal: 90)
            TableColumn("Kedaluwarsa", value: \.expires) { profile in
                Text(profile.expiryText())
                    .foregroundStyle(profile.status() == .valid ? Color.primary : profile.status().color)
            }
            .width(min: 100, ideal: 120)
        }
        .contextMenu(forSelectionType: ProvisioningProfile.ID.self) { ids in
            let items = library.profiles.filter { ids.contains($0.id) }
            if let first = items.first, items.count == 1 {
                Button("Tampilkan di Finder") { NSWorkspace.shared.activateFileViewerSelecting([first.url]) }
                Button("Salin UUID") { copy(first.uuid) }
                Button("Salin Bundle ID") { copy(first.bundleID) }
                Divider()
            }
            if !items.isEmpty {
                Button(items.count == 1 ? "Pindahkan ke Tempat Sampah" : "Pindahkan \(items.count) ke Tempat Sampah",
                       role: .destructive) { pendingTrash = items }
            }
        } primaryAction: { ids in
            if let url = library.profiles.first(where: { ids.contains($0.id) })?.url {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        }
        .overlay {
            if library.hasLoaded && rows.isEmpty {
                ContentUnavailableView(library.profiles.isEmpty ? "Tidak ada profil" : "Tidak ada yang cocok",
                                       systemImage: "checkmark.seal")
            }
        }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

private struct ProfileDetail: View {
    let profile: ProvisioningProfile
    let isSuperseded: Bool

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(profile.name).font(.headline)
                    Label(profile.expiryText(), systemImage: profile.status().symbol)
                        .foregroundStyle(profile.status().color)
                    if isSuperseded {
                        Text("Sudah ada versi lebih baru; yang ini aman dibuang.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            Section("Identitas") {
                LabeledContent("Bundle ID") { Text(profile.bundleID).font(.callout.monospaced()) }
                LabeledContent("App ID", value: profile.appIDName)
                LabeledContent("Tim", value: "\(profile.teamName) (\(profile.teamID))")
                LabeledContent("Jenis", value: profile.kind.rawValue)
                LabeledContent("Platform", value: profile.platforms.joined(separator: ", "))
                LabeledContent("Dikelola Xcode", value: profile.isXcodeManaged ? "Ya" : "Tidak")
            }
            Section("Isi") {
                LabeledContent("Perangkat", value: profile.kind == .appStore ? String(localized: "Semua (App Store)")
                               : profile.kind == .enterprise ? String(localized: "Semua (Enterprise)") : "\(profile.deviceCount)")
                LabeledContent("Sertifikat", value: "\(profile.certificateCount)")
                if let aps = profile.apsEnvironment { LabeledContent("Push", value: aps) }
                LabeledContent("Dibuat", value: profile.created.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Berakhir", value: profile.expires.formatted(date: .abbreviated, time: .omitted))
            }
            if !profile.entitlements.isEmpty {
                Section("Entitlement") {
                    ForEach(profile.entitlements, id: \.self) { key in
                        Text(key.replacingOccurrences(of: "com.apple.developer.", with: ""))
                            .font(.caption.monospaced())
                            .help(key)
                    }
                }
            }
            Section("UUID") {
                Text(profile.uuid).font(.caption.monospaced()).textSelection(.enabled)
            }
        }
        .formStyle(.grouped)
    }
}

extension ProvisioningProfile {
    func expiryText(now: Date = .now) -> String {
        let days = daysLeft(now: now)
        if status(now: now) == .expired { return days > -1 ? String(localized: "Habis hari ini") : String(localized: "Habis \(-days) hari lalu") }
        return days == 0 ? String(localized: "Habis hari ini") : String(localized: "\(days) hari lagi")
    }
}

extension ProvisioningProfile.Status {
    var symbol: String {
        switch self {
        case .valid: "checkmark.seal.fill"
        case .expiringSoon: "exclamationmark.triangle.fill"
        case .expired: "xmark.seal.fill"
        }
    }

    var color: Color {
        switch self {
        case .valid: .green
        case .expiringSoon: .orange
        case .expired: .secondary
        }
    }
}

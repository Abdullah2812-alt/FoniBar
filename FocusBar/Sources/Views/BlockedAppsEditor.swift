//
//  BlockedAppsEditor.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import UniformTypeIdentifiers

/// Daftar app pengalih, bisa ditambah dari Finder atau dari app yang sedang terbuka.
struct BlockedAppsEditor: View {
    @State private var bundleIDs = Preferences.blockedApps

    var body: some View {
        if bundleIDs.isEmpty {
            Text("Belum ada app. Tambahkan misalnya Discord, Steam, atau Music.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        ForEach(bundleIDs, id: \.self) { bundleID in
            HStack {
                Image(nsImage: AppLookup.icon(for: bundleID))
                    .resizable()
                    .frame(width: 20, height: 20)
                Text(AppLookup.name(for: bundleID))
                Spacer()
                Button {
                    update(bundleIDs.filter { $0 != bundleID })
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("Hapus dari daftar")
            }
        }
        HStack {
            Menu("Dari app yang terbuka") {
                ForEach(runningApps, id: \.bundleID) { app in
                    Button(app.name) { add([app.bundleID]) }
                }
            }
            .fixedSize()
            Button("Pilih dari Applications…", action: pickFromFinder)
        }
    }

    private var runningApps: [(bundleID: String, name: String)] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app in
                guard let id = app.bundleIdentifier,
                      id != Bundle.main.bundleIdentifier,
                      !bundleIDs.contains(id) else { return nil }
                return (id, app.localizedName ?? id)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func pickFromFinder() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(filePath: "/Applications")
        panel.prompt = String(localized: "Tambahkan")
        guard panel.runModal() == .OK else { return }
        add(panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier })
    }

    private func add(_ ids: [String]) {
        var result = bundleIDs
        for id in ids where !result.contains(id) {
            result.append(id)
        }
        update(result)
    }

    private func update(_ ids: [String]) {
        withAnimation { bundleIDs = ids }
        Preferences.blockedApps = ids
    }
}

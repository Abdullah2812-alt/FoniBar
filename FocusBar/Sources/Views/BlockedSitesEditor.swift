//
//  BlockedSitesEditor.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct BlockedSitesEditor: View {
    @State private var domains = Preferences.blockedSites
    @State private var input = ""

    private let presets = ["youtube.com", "x.com", "instagram.com", "reddit.com", "tiktok.com", "facebook.com"]
    private var guardian: DistractionGuard { AppServices.shared.distractionGuard }

    var body: some View {
        ForEach(domains, id: \.self) { domain in
            HStack {
                Image(systemName: "globe")
                    .foregroundStyle(.secondary)
                    .frame(width: 20)
                Text(domain)
                Spacer()
                Button {
                    update(domains.filter { $0 != domain })
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("Hapus dari daftar")
            }
        }

        HStack {
            TextField("youtube.com", text: $input)
                .textFieldStyle(.roundedBorder)
                .onSubmit(addInput)
            Button("Tambah", action: addInput)
                .disabled(SiteMatcher.normalize(input) == nil)
            Menu("Cepat") {
                ForEach(presets.filter { !domains.contains($0) }, id: \.self) { domain in
                    Button(domain) { add(domain) }
                }
            }
            .fixedSize()
        }

        Text("Didukung: Safari, Chrome, Arc, Brave, Edge, Vivaldi, Opera. Firefox belum bisa.")
            .font(.caption)
            .foregroundStyle(.secondary)

        ForEach(guardian.deniedBrowsers.sorted(), id: \.self) { bundleID in
            VStack(alignment: .leading, spacing: 6) {
                Label("Izin untuk \(AppLookup.name(for: bundleID)) ditolak", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text("Buka System Settings → Privacy & Security → Automation, lalu nyalakan \(AppLookup.name(for: bundleID)) di bawah Fonibar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Buka Pengaturan Automation") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    Button("Coba lagi") {
                        guardian.retryPermission(for: bundleID)
                    }
                }
            }
        }
    }

    private func addInput() {
        guard let domain = SiteMatcher.normalize(input) else { return }
        add(domain)
        input = ""
    }

    private func add(_ domain: String) {
        guard !domains.contains(domain) else { return }
        update(domains + [domain])
    }

    private func update(_ list: [String]) {
        withAnimation { domains = list }
        Preferences.blockedSites = list
    }
}

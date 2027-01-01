//
//  ProjectsView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftUI

struct ProjectsView: View {
    private var projects: ProjectLibrary { AppServices.shared.projects }
    @State private var search = ""
    @State private var selection: DevProject.ID?

    private var rows: [DevProject] {
        ProjectScanner.match(search, in: projects.ordered)
    }

    var body: some View {
        Table(rows, selection: $selection) {
            TableColumn("Nama") { project in
                HStack(spacing: 8) {
                    Image(systemName: project.kind.symbol)
                        .frame(width: 18)
                        .foregroundStyle(.secondary)
                    Text(project.name).fontWeight(.medium).lineLimit(1)
                    if projects.pinned.contains(project.id) {
                        Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.orange)
                    }
                }
            }
            .width(min: 160, ideal: 220)
            TableColumn("Jenis") { Text($0.kind.rawValue).foregroundStyle(.secondary) }
                .width(min: 70, ideal: 100)
            TableColumn("Branch") { project in
                if let branch = project.branch {
                    Label(branch, systemImage: "arrow.triangle.branch")
                        .font(.callout.monospaced())
                        .lineLimit(1)
                }
            }
            .width(min: 80, ideal: 140)
            TableColumn("Terakhir dibuka") { project in
                Text(lastOpenedText(project)).foregroundStyle(.secondary).lineLimit(1)
            }
            .width(min: 120, ideal: 170)
            TableColumn("Lokasi") { project in
                Text((project.root.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            .width(min: 120, ideal: 200)
            TableColumn("") { project in
                OpenButton(project: project)
            }
            .width(110)
        }
        .contextMenu(forSelectionType: DevProject.ID.self) { ids in
            if let project = rows.first(where: { ids.contains($0.id) }) {
                menu(for: project)
            }
        } primaryAction: { ids in
            if let project = rows.first(where: { ids.contains($0.id) }) { projects.open(project) }
        }
        .overlay {
            if projects.hasLoaded && rows.isEmpty {
                ContentUnavailableView(projects.projects.isEmpty ? "Belum ada project" : "Tidak ada yang cocok",
                                       systemImage: "folder",
                                       description: Text(projects.projects.isEmpty ? "Project muncul setelah dibuka di Xcode, VS Code, Cursor, atau editor sejenis." : ""))
            } else if !projects.hasLoaded {
                ProgressView()
            }
        }
        .navigationTitle("Project")
        .navigationSubtitle(projects.hasLoaded ? "\(projects.projects.count) project" : "")
        .searchable(text: $search, prompt: String(localized: "Cari project"))
        .toolbar {
            Button("Muat ulang", systemImage: "arrow.clockwise") { Task { await projects.load() } }
                .disabled(projects.isLoading)
        }
        .task { await projects.load() }
    }

    @ViewBuilder
    private func menu(for project: DevProject) -> some View {
        ForEach(projects.editors) { editor in
            if projects.target(for: project, editor: editor) != nil {
                Button("Buka di \(editor.name)") { projects.open(project, with: editor) }
            }
        }
        Divider()
        Button("Buka di Terminal") { projects.openInTerminal(project) }
        Button("Tampilkan di Finder") { projects.revealInFinder(project) }
        Button("Salin path") {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(project.root.path, forType: .string)
        }
        Divider()
        Button(projects.pinned.contains(project.id) ? "Lepas sematan" : "Sematkan di atas") { projects.togglePin(project) }
    }

    private func lastOpenedText(_ project: DevProject) -> String {
        guard project.lastOpened > .distantPast else { return "—" }
        let app = projects.editor(project.lastApp)?.name ?? EditorCatalog.vscodeFamily.first { $0.storage == project.lastApp }?.app ?? ""
        let time = project.lastOpened.formatted(.relative(presentation: .named))
        return app.isEmpty ? time : "\(time) · \(app)"
    }
}

/// Tombol "Buka" dengan editor bawaan, plus menu editor lain.
private struct OpenButton: View {
    let project: DevProject
    private var projects: ProjectLibrary { AppServices.shared.projects }

    var body: some View {
        let editor = projects.defaultEditor(for: project)
        Menu {
            ForEach(projects.editors) { other in
                if projects.target(for: project, editor: other) != nil {
                    Button(other.name) { projects.open(project, with: other) }
                }
            }
            Divider()
            Button("Terminal") { projects.openInTerminal(project) }
            Button("Finder") { projects.revealInFinder(project) }
        } label: {
            if let editor {
                Label {
                    Text("Buka")
                } icon: {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: editor.appURL.path))
                }
            } else {
                Text("Buka")
            }
        } primaryAction: {
            projects.open(project)
        }
        .menuStyle(.button)
        .controlSize(.small)
        .fixedSize()
        .help(editor.map { String(localized: "Buka di \($0.name)") } ?? String(localized: "Tampilkan di Finder"))
    }
}

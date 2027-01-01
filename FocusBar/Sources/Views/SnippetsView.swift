//
//  SnippetsView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftUI

struct SnippetsView: View {
    private var library: SnippetLibrary { AppServices.shared.snippets }
    @State private var search = ""
    @State private var editing: CommandSnippet?
    @State private var pendingDelete: CommandSnippet?
    @State private var message: String?

    private var rows: [CommandSnippet] { SnippetExpander.match(search, in: library.snippets) }

    var body: some View {
        List {
            ForEach(rows) { snippet in
                SnippetRow(snippet: snippet, message: $message) { editing = snippet }
                    .contextMenu {
                        Button("Salin") { message = library.copy(snippet) }
                        Button("Jalankan di Terminal") { message = library.run(snippet) }
                        Divider()
                        Button("Edit…") { editing = snippet }
                        Button("Duplikat") {
                            var copy = snippet
                            copy.id = UUID(); copy.name += String(localized: " (salinan)"); copy.useCount = 0; copy.lastUsed = nil
                            library.upsert(copy)
                        }
                        Divider()
                        Button("Hapus…", role: .destructive) { pendingDelete = snippet }
                    }
            }
        }
        .listStyle(.inset(alternatesRowBackgrounds: true))
        .overlay {
            if rows.isEmpty {
                ContentUnavailableView(search.isEmpty ? "Belum ada snippet" : "Tidak ada yang cocok",
                                       systemImage: "terminal",
                                       description: Text(search.isEmpty ? "Simpan perintah yang sering kamu ketik, lalu salin atau jalankan dari sini atau dari Quick Capture (snip / run)." : ""))
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let message {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(.bar)
                    .onTapGesture { self.message = nil }
            }
        }
        .navigationTitle("Snippet")
        .navigationSubtitle("\(library.snippets.count) perintah")
        .searchable(text: $search, prompt: String(localized: "Cari nama atau perintah"))
        .toolbar {
            Button("Snippet baru", systemImage: "plus") {
                editing = CommandSnippet(name: "", command: "", directory: .activeProject)
            }
        }
        .sheet(item: $editing) { snippet in
            SnippetEditor(snippet: snippet) { library.upsert($0) }
        }
        .confirmationDialog("Hapus \"\(pendingDelete?.name ?? "")\"?",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            presenting: pendingDelete) { snippet in
            Button("Hapus", role: .destructive) { library.delete(snippet) }
            Button("Batal", role: .cancel) {}
        } message: { snippet in
            Text(snippet.command)
        }
        .task { library.load() }
    }
}

private struct SnippetRow: View {
    let snippet: CommandSnippet
    @Binding var message: String?
    let edit: () -> Void
    private var library: SnippetLibrary { AppServices.shared.snippets }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "terminal")
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(snippet.name).fontWeight(.medium)
                Text(snippet.command)
                    .font(.callout.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .textSelection(.enabled)
                HStack(spacing: 10) {
                    Label(snippet.directory.title, systemImage: "folder")
                    if snippet.useCount > 0 {
                        Text("Dipakai \(snippet.useCount)×")
                    }
                }
                .font(.caption)
                .foregroundStyle(.tertiary)
            }
            Spacer()
            Button("Salin", systemImage: "doc.on.doc") { message = library.copy(snippet) }
                .labelStyle(.iconOnly)
                .help("Salin perintah (variabel sudah diisi)")
            Button("Jalankan", systemImage: "play.fill") { message = library.run(snippet) }
                .help("Jalankan di Terminal")
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: edit)
    }
}

private struct SnippetEditor: View {
    @State var snippet: CommandSnippet
    let save: (CommandSnippet) -> Void
    @Environment(\.dismiss) private var dismiss

    private enum Folder: Hashable { case none, activeProject, fixed }
    @State private var folder: Folder = .none
    @State private var fixedPath = ""

    init(snippet: CommandSnippet, save: @escaping (CommandSnippet) -> Void) {
        _snippet = State(initialValue: snippet)
        self.save = save
        switch snippet.directory {
        case .none: _folder = State(initialValue: .none)
        case .activeProject: _folder = State(initialValue: .activeProject)
        case .fixed(let path):
            _folder = State(initialValue: .fixed)
            _fixedPath = State(initialValue: path)
        }
    }

    private var canSave: Bool {
        !snippet.name.trimmingCharacters(in: .whitespaces).isEmpty
            && !snippet.command.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (folder != .fixed || !fixedPath.isEmpty)
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                TextField("Nama", text: $snippet.name, prompt: Text("Pod install"))
                VStack(alignment: .leading, spacing: 6) {
                    Text("Perintah")
                    TextEditor(text: $snippet.command)
                        .font(.body.monospaced())
                        .frame(minHeight: 70)
                        .scrollContentBackground(.hidden)
                        .padding(6)
                        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 6))
                    HStack(spacing: 6) {
                        Text("Variabel:").foregroundStyle(.secondary)
                        ForEach(SnippetExpander.variables, id: \.name) { variable in
                            Button("{\(variable.name)}") { snippet.command += "{\(variable.name)}" }
                                .buttonStyle(.link)
                                .help(variable.detail)
                        }
                    }
                    .font(.caption)
                }
                Picker("Jalankan di", selection: $folder) {
                    Text("Folder home").tag(Folder.none)
                    Text("Project aktif").tag(Folder.activeProject)
                    Text("Folder tertentu…").tag(Folder.fixed)
                }
                if folder == .fixed {
                    LabeledContent("Folder") {
                        HStack {
                            Text(fixedPath.isEmpty ? "Belum dipilih" : (fixedPath as NSString).abbreviatingWithTildeInPath)
                                .foregroundStyle(fixedPath.isEmpty ? .secondary : .primary)
                                .lineLimit(1)
                                .truncationMode(.head)
                            Button("Pilih…", action: chooseFolder)
                        }
                    }
                }
            }
            .formStyle(.grouped)

            HStack {
                Text("\"Project aktif\" = project Xcode yang sedang terbuka.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Batal", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Simpan") {
                    snippet.name = snippet.name.trimmingCharacters(in: .whitespaces)
                    snippet.command = snippet.command.trimmingCharacters(in: .whitespacesAndNewlines)
                    snippet.directory = switch folder {
                    case .none: .none
                    case .activeProject: .activeProject
                    case .fixed: .fixed(fixedPath)
                    }
                    save(snippet)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
            .padding(16)
        }
        .frame(width: 520)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.prompt = String(localized: "Pilih")
        if panel.runModal() == .OK, let url = panel.url { fixedPath = url.path }
    }
}

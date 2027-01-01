//
//  CommandSnippets.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Foundation
import Observation

nonisolated struct CommandSnippet: Identifiable, Codable, Equatable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var command: String
    var directory: SnippetDirectory = .none
    var lastUsed: Date?
    var useCount = 0
}

nonisolated enum SnippetDirectory: Codable, Equatable, Hashable, Sendable {
    /// Folder home (Terminal biasa).
    case none
    /// Project Xcode yang sedang terbuka, atau project yang terakhir dibuka.
    case activeProject
    case fixed(String)

    var title: String {
        switch self {
        case .none: "Folder home"
        case .activeProject: "Project aktif"
        case .fixed(let path): (path as NSString).abbreviatingWithTildeInPath
        }
    }
}

/// Mengganti {project}, {branch}, {clipboard}, dan {date} di perintah.
nonisolated enum SnippetExpander {
    static let variables: [(name: String, detail: String)] = [
        ("project", String(localized: "path project aktif")),
        ("branch", String(localized: "branch git project aktif")),
        ("clipboard", String(localized: "teks di clipboard")),
        ("date", String(localized: "tanggal hari ini (2026-12-26)")),
    ]

    struct Result: Equatable {
        let command: String
        /// Variabel yang dipakai tapi nilainya tidak ada (misalnya belum ada project).
        let missing: [String]
    }

    /// Nilai dimasukkan dalam tanda kutip tunggal supaya spasi atau karakter aneh aman di shell.
    static func expand(_ command: String, values: [String: String]) -> Result {
        var output = ""
        var missing: [String] = []
        var rest = Substring(command)
        while let open = rest.firstIndex(of: "{") {
            let afterOpen = rest.index(after: open)
            // "{" tanpa pasangan: sisa teks ditambahkan apa adanya setelah loop.
            guard let close = rest[afterOpen...].firstIndex(of: "}") else { break }
            output += rest[..<open]
            let name = String(rest[afterOpen..<close])
            if variables.contains(where: { $0.name == name }) {
                if let value = values[name], !value.isEmpty {
                    output += shellQuoted(value)
                } else {
                    if !missing.contains(name) { missing.append(name) }
                    output += "{\(name)}"
                }
            } else {
                // Bukan variabel kita (misalnya ${HOME} atau kurung kurawal shell): biarkan apa adanya.
                output += rest[open...close]
            }
            rest = rest[rest.index(after: close)...]
        }
        output += rest
        return Result(command: output, missing: missing)
    }

    static func usedVariables(in command: String) -> [String] {
        variables.map(\.name).filter { command.contains("{\($0)}") }
    }

    static func shellQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// Isi file .command yang dibuka Terminal: pindah folder, tampilkan perintah, jalankan,
    /// lalu tetap di shell supaya hasilnya bisa dibaca.
    static func script(command: String, directory: String?) -> String {
        var lines = ["#!/bin/zsh -l", "clear"]
        if let directory { lines.append("cd \(shellQuoted(directory)) || exit 1") }
        // Hanya tanda ❯ yang diwarnai; perintahnya dicetak apa adanya (aman untuk %).
        lines.append("print -nP '%F{208}❯%f '")
        lines.append("print -r -- \(shellQuoted(command))")
        lines.append(command)
        lines.append("print")
        lines.append("exec zsh -l")
        return lines.joined(separator: "\n") + "\n"
    }

    /// Cocokkan nama atau isi perintah; yang sering dipakai di atas.
    static func match(_ query: String, in snippets: [CommandSnippet]) -> [CommandSnippet] {
        let words = query.lowercased().split(separator: " ").map(String.init)
        let sorted = snippets.sorted {
            ($0.useCount, $0.lastUsed ?? .distantPast) > ($1.useCount, $1.lastUsed ?? .distantPast)
        }
        guard !words.isEmpty else { return sorted }
        return sorted.filter { snippet in
            let haystack = "\(snippet.name) \(snippet.command)".lowercased()
            return words.allSatisfy { haystack.contains($0) }
        }
        // Nama yang diawali kata pertama didahulukan.
        .sorted { lhs, rhs in
            let l = lhs.name.lowercased().hasPrefix(words[0]), r = rhs.name.lowercased().hasPrefix(words[0])
            return l && !r
        }
    }
}

extension CommandSnippet {
    /// Contoh awal untuk developer iOS/Flutter; bisa diubah atau dihapus.
    static let defaults: [CommandSnippet] = [
        .init(name: String(localized: "Pod install"), command: "pod install", directory: .activeProject),
        .init(name: String(localized: "Pod install (update repo)"), command: "pod install --repo-update", directory: .activeProject),
        .init(name: "Flutter bersih", command: "flutter clean && flutter pub get", directory: .activeProject),
        .init(name: "Flutter run web", command: "flutter run -d chrome", directory: .activeProject),
        .init(name: "Git sinkron", command: "git fetch --all --prune && git status -sb", directory: .activeProject),
        .init(name: "Git push branch", command: "git push -u origin {branch}", directory: .activeProject),
        .init(name: "Swift test", command: "swift test", directory: .activeProject),
        .init(name: "Siapa di port 3000", command: "lsof -nP -iTCP:3000 -sTCP:LISTEN"),
        .init(name: String(localized: "Buka Simulator"), command: "open -a Simulator"),
    ]
}

@Observable
final class SnippetLibrary {
    private(set) var snippets: [CommandSnippet] = []
    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private var loaded = false

    init(fileURL: URL = URL.applicationSupportDirectory.appending(path: "FocusBar/snippets.json")) {
        self.fileURL = fileURL
    }

    func load() {
        guard !loaded else { return }
        loaded = true
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? Self.decoder.decode([CommandSnippet].self, from: data) {
            snippets = decoded
        } else if !FileManager.default.fileExists(atPath: fileURL.path) {
            // Pertama kali: isi contoh. File rusak tidak ditimpa diam-diam.
            snippets = CommandSnippet.defaults
            save()
        }
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    var sorted: [CommandSnippet] { SnippetExpander.match("", in: snippets) }

    func upsert(_ snippet: CommandSnippet) {
        load()
        if let index = snippets.firstIndex(where: { $0.id == snippet.id }) {
            snippets[index] = snippet
        } else {
            snippets.append(snippet)
        }
        save()
    }

    func delete(_ snippet: CommandSnippet) {
        snippets.removeAll { $0.id == snippet.id }
        save()
    }

    // MARK: Menjalankan

    func values() -> [String: String] {
        let services = AppServices.shared
        var values: [String: String] = [
            "date": Date.now.formatted(.iso8601.year().month().day()),
        ]
        if let project = activeProjectURL() { values["project"] = project.path }
        if let branch = services.git.status?.branch { values["branch"] = branch }
        if let text = NSPasteboard.general.string(forType: .string) { values["clipboard"] = text }
        return values
    }

    func activeProjectURL() -> URL? {
        let services = AppServices.shared
        if let root = services.git.status?.root { return root }
        return services.projects.projects.max { $0.lastOpened < $1.lastOpened }?.root
    }

    func expanded(_ snippet: CommandSnippet) -> SnippetExpander.Result {
        SnippetExpander.expand(snippet.command, values: values())
    }

    func directory(for snippet: CommandSnippet) -> String? {
        switch snippet.directory {
        case .none: nil
        case .activeProject: activeProjectURL()?.path
        case .fixed(let path): path
        }
    }

    /// Pesan error, atau nil kalau siap dipakai.
    func problem(with snippet: CommandSnippet) -> String? {
        let result = expanded(snippet)
        if let name = result.missing.first {
            return name == "project" || name == "branch"
                ? String(localized: "Belum ada project aktif untuk {\(name)}. Buka project di Xcode dulu.")
                : String(localized: "Nilai {\(name)} kosong.")
        }
        if snippet.directory == .activeProject, directory(for: snippet) == nil {
            return String(localized: "Belum ada project aktif. Buka project di Xcode dulu.")
        }
        return nil
    }

    @discardableResult
    func copy(_ snippet: CommandSnippet) -> String? {
        if let problem = problem(with: snippet) { return problem }
        AppServices.shared.clipboard.copyText(expanded(snippet).command)
        markUsed(snippet)
        return nil
    }

    /// Jalankan di jendela Terminal baru lewat file .command (tanpa izin Automation).
    @discardableResult
    func run(_ snippet: CommandSnippet) -> String? {
        if let problem = problem(with: snippet) { return problem }
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            return String(localized: "Terminal tidak ditemukan.")
        }
        let folder = FileManager.default.temporaryDirectory.appending(path: "Fonibar-snippets", directoryHint: .isDirectory)
        let file = folder.appending(path: "\(snippet.name.filter { $0.isLetter || $0.isNumber })-\(UUID().uuidString.prefix(6)).command")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try SnippetExpander.script(command: expanded(snippet).command, directory: directory(for: snippet))
                .write(to: file, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
        } catch {
            return error.localizedDescription
        }
        NSWorkspace.shared.open([file], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
        markUsed(snippet)
        return nil
    }

    private func markUsed(_ snippet: CommandSnippet) {
        guard let index = snippets.firstIndex(where: { $0.id == snippet.id }) else { return }
        snippets[index].useCount += 1
        snippets[index].lastUsed = .now
        save()
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(snippets).write(to: fileURL, options: .atomic)
        } catch {
            // Penyimpanan gagal bukan alasan untuk crash; perubahan tetap ada sampai app ditutup.
        }
    }
}

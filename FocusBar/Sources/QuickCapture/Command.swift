//
//  Command.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

/// Aksi untuk simulator yang sedang menyala.
enum SimCommand: Equatable {
    case appearance(dark: Bool)
    case statusBar
    case resetStatusBar
    case screenshot
    case openURL(String)
    case boot(query: String)
    case shutdown
}

/// "awake", "awake 2j", "awake off".
enum AwakeAction: Equatable {
    /// nil = sampai dimatikan.
    case on(TimeInterval?)
    case off
}

enum Command: Equatable {
    case empty
    case focus(minutes: Int?)
    case task(String)
    case simulator(SimCommand)
    /// "sim" saja atau "sim url" tanpa alamat: belum lengkap, Enter tidak melakukan apa-apa.
    case incomplete(String)
    case dashboard(DashboardView.Section?)
    /// Tugas baru dari nama branch git project Xcode yang aktif.
    case branchTask
    case awake(AwakeAction)
    /// "proj bri": buka project yang cocok di editor bawaannya.
    case project(String)
    case uuid
    /// "port 3000": buka localhost:3000 di browser.
    case port(Int)
    /// "snip pod": salin snippet; "run pod": jalankan di Terminal.
    case snippet(query: String, run: Bool)

    init(_ raw: String) {
        let text = raw.trimmingCharacters(in: .whitespaces)
        let words = text.split(separator: " ").map(String.init)
        let lower = words.map { $0.lowercased() }

        guard let first = lower.first else {
            self = .empty
            return
        }

        switch first {
        // `where` hanya berlaku untuk pola tepat di depannya, jadi ditulis di keduanya.
        case "fokus" where words.count <= 2, "focus" where words.count <= 2:
            let minutes = words.count == 2 ? Int(words[1]) : nil
            if words.count == 2, minutes == nil {
                self = .task(text)
            } else {
                self = .focus(minutes: minutes.map { min(max($0, 1), 180) })
            }

        case "sim":
            self = Self.simulator(Array(words.dropFirst()), fallback: text)

        case "awake" where words.count <= 2:
            if words.count == 1 {
                self = .awake(.on(nil))
            } else if ["off", "mati", "stop"].contains(lower[1]) {
                self = .awake(.off)
            } else if let duration = AwakeDuration.parse(lower[1]) {
                self = .awake(.on(duration))
            } else {
                self = .task(text)
            }

        case "uuid" where words.count == 1:
            self = .uuid

        case "snip", "snippet", "run":
            let query = words.dropFirst().joined(separator: " ")
            if query.isEmpty {
                self = first == "run" ? .incomplete(String(localized: "Ketik nama snippet, misalnya run pod")) : .dashboard(.snippets)
            } else {
                self = .snippet(query: query, run: first == "run")
            }

        case "port" where words.count <= 2:
            if words.count == 1 {
                self = .dashboard(.ports)
            } else if let number = Int(words[1]), (1...65535).contains(number) {
                self = .port(number)
            } else {
                self = .task(text)
            }

        case "proj", "project":
            let query = words.dropFirst().joined(separator: " ")
            self = query.isEmpty ? .incomplete(String(localized: "Ketik nama project, misalnya proj focus")) : .project(query)

        case "branch" where words.count == 1:
            self = .branchTask

        case "dashboard" where words.count == 1:
            self = .dashboard(nil)

        case "buka" where words.count == 2, "open" where words.count == 2:
            if let section = Self.sections[lower[1]] {
                self = .dashboard(section)
            } else {
                self = .task(text)
            }

        default:
            self = .task(text)
        }
    }

    private static let sections: [String: DashboardView.Section] = [
        "statistik": .stats, "stats": .stats,
        "ringkasan": .review, "review": .review, "summary": .review,
        "tugas": .tasks, "tasks": .tasks,
        "build": .builds, "builds": .builds,
        "penyimpanan": .storage, "storage": .storage,
        "simulator": .simulators, "simulators": .simulators,
        "doctor": .doctor,
        "profil": .profiles, "profile": .profiles, "profiles": .profiles,
        "project": .projects, "proyek": .projects, "projects": .projects,
        "port": .ports,
        "snippet": .snippets,
    ]

    private static func simulator(_ arguments: [String], fallback: String) -> Command {
        guard let sub = arguments.first?.lowercased() else {
            return .incomplete(String(localized: "Perintah simulator: dark, light, 941, reset, shot, url, boot, off"))
        }
        let rest = arguments.dropFirst().joined(separator: " ")
        switch sub {
        case "dark" where rest.isEmpty: return .simulator(.appearance(dark: true))
        case "light" where rest.isEmpty: return .simulator(.appearance(dark: false))
        case "941" where rest.isEmpty: return .simulator(.statusBar)
        case "reset" where rest.isEmpty: return .simulator(.resetStatusBar)
        case "shot", "screenshot": return rest.isEmpty ? .simulator(.screenshot) : .task(fallback)
        case "off", "shutdown": return rest.isEmpty ? .simulator(.shutdown) : .task(fallback)
        case "boot": return .simulator(.boot(query: rest))
        case "url", "open":
            return rest.isEmpty ? .incomplete(String(localized: "Ketik alamatnya, misalnya sim url myapp://home")) : .simulator(.openURL(rest))
        default:
            // "sim card baru" tetap jadi tugas biasa.
            return .task(fallback)
        }
    }

    static func snippetHint(_ query: String, run: Bool) -> String {
        let library = AppServices.shared.snippets
        guard let snippet = SnippetExpander.match(query, in: library.snippets).first else {
            return String(localized: "Tidak ada snippet \"\(query)\"")
        }
        if let problem = library.problem(with: snippet) { return problem }
        let command = library.expanded(snippet).command
        return run ? String(localized: "Enter: jalankan \(command) di Terminal") : String(localized: "Enter: salin \(command)")
    }

    static func projectHint(_ query: String) -> String {
        let library = AppServices.shared.projects
        guard let project = ProjectScanner.match(query, in: library.ordered).first else {
            return library.hasLoaded ? String(localized: "Tidak ada project \"\(query)\"") : String(localized: "Memuat daftar project…")
        }
        let editor = library.defaultEditor(for: project)?.name ?? "Finder"
        return String(localized: "Enter: buka \(project.name) di \(editor)")
    }

    static var branchTaskTitle: String? {
        AppServices.shared.git.status?.branch.flatMap(GitParser.taskTitle(fromBranch:))
    }

    var symbol: String {
        switch self {
        case .empty: "sparkle"
        case .focus: "timer"
        case .task: "checklist"
        case .simulator, .incomplete: "iphone"
        case .dashboard(let section): section?.symbol ?? "rectangle.grid.2x2"
        case .branchTask: "arrow.triangle.branch"
        case .awake: "cup.and.saucer"
        case .project: "folder"
        case .uuid: "number"
        case .port: "network"
        case .snippet(_, let run): run ? "play.fill" : "terminal"
        }
    }

    var hint: String {
        switch self {
        case .empty: String(localized: "Enter untuk simpan · Esc untuk tutup · ketik \"sim\" atau \"buka\" untuk perintah")
        case .focus(let minutes): String(localized: "Enter: mulai fokus \(minutes ?? Preferences.focusMinutes) menit")
        case .task: String(localized: "Enter: simpan sebagai tugas")
        case .incomplete(let message): message
        case .dashboard(let section): String(localized: "Enter: buka \(section?.title ?? "Dashboard")")
        case .branchTask:
            if let title = Self.branchTaskTitle {
                String(localized: "Enter: tambah tugas \"\(title)\"")
            } else if let branch = AppServices.shared.git.status?.branchLabel {
                "Branch \(branch) bukan branch fitur"
            } else {
                String(localized: "Tidak ada repo git dari project Xcode yang terbuka")
            }
        case .project(let query):
            Self.projectHint(query)
        case .uuid: String(localized: "Enter: salin UUID baru")
        case .snippet(let query, let run):
            Self.snippetHint(query, run: run)
        case .port(let number):
            if let port = AppServices.shared.ports.port(number) {
                String(localized: "Enter: buka localhost:\(number) (\(port.displayName))")
            } else {
                String(localized: "Enter: buka localhost:\(number) di browser")
            }
        case .awake(.on(nil)): String(localized: "Enter: jaga Mac tetap menyala sampai dimatikan")
        case .awake(.on(let duration?)): String(localized: "Enter: jaga Mac tetap menyala \(duration.shortDuration)")
        case .awake(.off): String(localized: "Enter: biarkan Mac tidur seperti biasa")
        case .simulator(let sim):
            switch sim {
            case .appearance(let dark): String(localized: "Enter: \(dark ? "Dark" : "Light") mode di simulator yang menyala")
            case .statusBar: String(localized: "Enter: status bar 9:41, sinyal & baterai penuh")
            case .resetStatusBar: "Enter: kembalikan status bar normal"
            case .screenshot: String(localized: "Enter: screenshot ke Desktop")
            case .openURL(let url): String(localized: "Enter: buka \(url) di simulator")
            case .boot(let query): query.isEmpty ? String(localized: "Enter: nyalakan simulator yang terakhir dipakai") : String(localized: "Enter: nyalakan simulator \"\(query)\"")
            case .shutdown: String(localized: "Enter: matikan semua simulator yang menyala")
            }
        }
    }
}

struct CommandSuggestion: Identifiable, Equatable {
    let template: String
    let detail: String
    var id: String { template }

    static let all: [CommandSuggestion] = [
        .init(template: String(localized: "fokus 25"), detail: String(localized: "Mulai sesi fokus")),
        .init(template: "sim dark", detail: String(localized: "Dark mode di simulator")),
        .init(template: "sim light", detail: String(localized: "Light mode di simulator")),
        .init(template: "sim 941", detail: String(localized: "Status bar rapi untuk screenshot")),
        .init(template: "sim reset", detail: "Status bar normal"),
        .init(template: "sim shot", detail: String(localized: "Screenshot ke Desktop")),
        .init(template: "sim url ", detail: String(localized: "Buka URL atau deep link")),
        .init(template: "sim boot ", detail: String(localized: "Nyalakan simulator")),
        .init(template: "sim off", detail: String(localized: "Matikan simulator")),
        .init(template: String(localized: "buka build"), detail: String(localized: "Waktu build")),
        .init(template: String(localized: "buka simulator"), detail: String(localized: "Daftar simulator")),
        .init(template: String(localized: "buka penyimpanan"), detail: "Pembersih Xcode"),
        .init(template: String(localized: "buka statistik"), detail: String(localized: "Statistik fokus")),
        .init(template: String(localized: "buka ringkasan"), detail: String(localized: "Ringkasan mingguan")),
        .init(template: String(localized: "buka tugas"), detail: String(localized: "Daftar tugas")),
        .init(template: String(localized: "buka doctor"), detail: String(localized: "Cek tool developer")),
        .init(template: String(localized: "buka profil"), detail: "Provisioning profile"),
        .init(template: "dashboard", detail: String(localized: "Buka Dashboard")),
        .init(template: "branch", detail: String(localized: "Tugas dari branch git aktif")),
        .init(template: "proj ", detail: String(localized: "Buka project")),
        .init(template: "uuid", detail: String(localized: "Salin UUID baru")),
        .init(template: "snip ", detail: String(localized: "Salin snippet perintah")),
        .init(template: "run ", detail: String(localized: "Jalankan snippet di Terminal")),
        .init(template: "port", detail: String(localized: "Port yang sedang dipakai")),
        .init(template: "port ", detail: String(localized: "Buka localhost:port di browser")),
        .init(template: "awake", detail: String(localized: "Jaga Mac tetap menyala")),
        .init(template: "awake 1j", detail: String(localized: "Jaga Mac tetap menyala 1 jam")),
        .init(template: "awake off", detail: String(localized: "Biarkan Mac tidur lagi")),
    ]

    /// Saran yang diawali teks yang sudah diketik; kosong kalau teks sudah persis sebuah perintah.
    static func matching(_ text: String) -> [CommandSuggestion] {
        let query = text.lowercased().trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return [] }
        // "proj fo" → nama project yang cocok.
        for prefix in ["proj ", "project "] where text.lowercased().hasPrefix(prefix) {
            let name = String(text.dropFirst(prefix.count))
            let projects = ProjectScanner.match(name, in: AppServices.shared.projects.ordered)
            let exact = projects.first?.name.caseInsensitiveCompare(name.trimmingCharacters(in: .whitespaces)) == .orderedSame
            if exact && projects.count == 1 { return [] }
            return projects.prefix(6).map { project in
                CommandSuggestion(template: "proj \(project.name)", detail: [project.kind.rawValue, project.branch].compactMap { $0 }.joined(separator: " · "))
            }
        }
        // "run po" / "snip po" → snippet yang cocok.
        for prefix in ["run ", "snip ", "snippet "] where text.lowercased().hasPrefix(prefix) {
            let name = String(text.dropFirst(prefix.count))
            let snippets = SnippetExpander.match(name, in: AppServices.shared.snippets.snippets)
            if snippets.count == 1, snippets[0].name.caseInsensitiveCompare(name.trimmingCharacters(in: .whitespaces)) == .orderedSame { return [] }
            let verb = prefix == "run " ? "run" : "snip"
            return snippets.prefix(6).map { CommandSuggestion(template: "\(verb) \($0.name)", detail: $0.command) }
        }
        let matches = all.filter { $0.template.hasPrefix(query) && $0.template.trimmingCharacters(in: .whitespaces) != query }
        return Array(matches.prefix(6))
    }
}

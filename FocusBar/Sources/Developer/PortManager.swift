//
//  PortManager.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Foundation
import Observation

/// Satu port TCP yang sedang mendengarkan, digabung per proses (IPv4 + IPv6 jadi satu baris).
nonisolated struct ListeningPort: Identifiable, Equatable, Sendable {
    let port: Int
    let pid: Int32
    let command: String
    /// "*", "127.0.0.1", "[::1]", …
    var addresses: [String]
    /// Baris perintah lengkap dari `ps`, misalnya "node …/vite --port 5173".
    var commandLine: String?
    /// Folder kerja proses (biasanya folder project).
    var directory: URL?

    var id: String { "\(pid):\(port)" }

    var isLocalOnly: Bool {
        addresses.allSatisfy { $0.hasPrefix("127.") || $0 == "[::1]" || $0 == "localhost" }
    }

    var url: URL { URL(string: "http://localhost:\(port)")! }

    var kind: PortKind { PortClassifier.kind(command: command, port: port, commandLine: commandLine) }
    var note: String? { PortClassifier.note(command: command, port: port) }

    /// Nama yang ditampilkan: tool yang menjalankan (vite, next, rails) kalau bisa dikenali.
    var displayName: String { PortClassifier.displayName(command: command, commandLine: commandLine) }
}

nonisolated enum PortKind: String, Sendable, CaseIterable {
    case devServer = "Dev server"
    case database = "Database"
    case app = "Aplikasi"
    case system = "Sistem"

    var symbol: String {
        switch self {
        case .devServer: "server.rack"
        case .database: "cylinder.split.1x2"
        case .app: "app"
        case .system: "gearshape"
        }
    }
}

nonisolated enum PortParser {
    /// Mengurai `lsof -nP -iTCP -sTCP:LISTEN -Fpcn`.
    /// Baris diawali satu huruf: p = pid, c = nama perintah, n = alamat:port.
    static func listening(_ output: String) -> [ListeningPort] {
        var result: [String: ListeningPort] = [:]
        var order: [String] = []
        var pid: Int32?
        var command = ""

        for line in output.split(separator: "\n") {
            guard let field = line.first else { continue }
            let value = String(line.dropFirst())
            switch field {
            case "p":
                pid = Int32(value)
                command = ""
            case "c":
                command = value
            case "n":
                guard let pid, let (address, port) = splitAddress(value) else { continue }
                let key = "\(pid):\(port)"
                if var existing = result[key] {
                    if !existing.addresses.contains(address) { existing.addresses.append(address) }
                    result[key] = existing
                } else {
                    result[key] = ListeningPort(port: port, pid: pid, command: command, addresses: [address])
                    order.append(key)
                }
            default:
                continue
            }
        }
        return order.compactMap { result[$0] }.sorted { ($0.port, $0.pid) < ($1.port, $1.pid) }
    }

    /// "*:3000" → ("*", 3000); "[::1]:5173" → ("[::1]", 5173).
    static func splitAddress(_ value: String) -> (String, Int)? {
        guard let colon = value.lastIndex(of: ":"), let port = Int(value[value.index(after: colon)...]) else { return nil }
        return (String(value[..<colon]), port)
    }

    /// `ps -o pid=,command= -p …` → [pid: baris perintah].
    static func commandLines(_ output: String) -> [Int32: String] {
        var result: [Int32: String] = [:]
        for line in output.split(separator: "\n") {
            let trimmed = line.drop { $0 == " " }
            guard let space = trimmed.firstIndex(of: " "), let pid = Int32(trimmed[..<space]) else { continue }
            result[pid] = trimmed[space...].trimmingCharacters(in: .whitespaces)
        }
        return result
    }

    /// `lsof -a -d cwd -p … -Fpn` → [pid: folder kerja].
    static func directories(_ output: String) -> [Int32: URL] {
        var result: [Int32: URL] = [:]
        var pid: Int32?
        for line in output.split(separator: "\n") {
            guard let field = line.first else { continue }
            let value = String(line.dropFirst())
            if field == "p" { pid = Int32(value) }
            if field == "n", let pid, value != "/" { result[pid] = URL(fileURLWithPath: value) }
        }
        return result
    }
}

nonisolated enum PortClassifier {
    private static let runtimes: Set<String> = [
        "node", "bun", "deno", "python", "python3", "ruby", "java", "php", "dart", "go",
        "uvicorn", "gunicorn", "flask", "rails", "puma", "dotnet", "beam.smp", "caddy", "nginx", "httpd",
    ]
    private static let databases: Set<String> = [
        "postgres", "mysqld", "mongod", "redis-server", "redis-ser", "memcached", "clickhouse", "influxd",
    ]
    private static let devPorts: Set<Int> = [3000, 3001, 3002, 4000, 4200, 5173, 5174, 8000, 8001, 8080, 8081, 8888, 9000, 19000, 19006]

    /// Proses sistem macOS yang wajar mendengarkan port.
    private static let systemCommands: Set<String> = ["rapportd", "ControlCenter", "ControlCe", "sharingd", "launchd", "mDNSResponder", "AirPlayXPCHelper", "remoted"]

    static func kind(command: String, port: Int, commandLine: String?) -> PortKind {
        let name = command.lowercased()
        if databases.contains(name) || name.hasPrefix("postgres") || name.hasPrefix("redis-") { return .database }
        if systemCommands.contains(command) { return .system }
        if runtimes.contains(name) || name.hasPrefix("python") { return .devServer }
        if devPorts.contains(port), !(commandLine ?? "").contains(".app/") { return .devServer }
        return .app
    }

    static func note(command: String, port: Int) -> String? {
        if command.hasPrefix("ControlCe"), port == 5000 || port == 7000 {
            return String(localized: "AirPlay Receiver · matikan di Settings → AirDrop & Handoff")
        }
        if port == 8081, command == "node" { return "Kemungkinan Metro bundler (React Native)." }
        if port == 5037 { return "ADB server (Android)." }
        return nil
    }

    static func displayName(command: String, commandLine: String?) -> String {
        // lsof memotong nama dan mengganti spasi dengan \x20.
        var clean = command.replacingOccurrences(of: "\\x20", with: " ")
        // Nama proses dibatasi macOS; buang kurung yang terpotong: "Helper (Renderer" → "Helper".
        if let open = clean.range(of: " ("), !clean.contains(")") { clean = String(clean[..<open.lowerBound]) }
        guard let commandLine, runtimes.contains(command.lowercased()) || command.lowercased().hasPrefix("python") else { return clean }
        let tools = ["vite", "next", "nuxt", "astro", "webpack", "react-scripts", "expo", "metro", "remix", "svelte-kit",
                     "nest", "nodemon", "ts-node", "tsx", "rails", "manage.py", "flask", "uvicorn", "gunicorn", "http.server", "jekyll"]
        let words = commandLine.split(separator: " ").map { ($0 as Substring).split(separator: "/").last.map(String.init) ?? "" }
        if let tool = words.first(where: { word in tools.contains { word == $0 || word.hasPrefix($0 + ".") } }) {
            return "\(clean) · \(tool)"
        }
        return clean
    }
}

@Observable
final class PortMonitor {
    private(set) var ports: [ListeningPort] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var lastError: String?

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false; hasLoaded = true }

        let result = await Shell.run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-Fpcn"], timeout: 10)
        // lsof keluar dengan status 1 kalau tidak ada yang cocok.
        guard result.succeeded || result.status == 1 else {
            lastError = result.error.isEmpty ? String(localized: "lsof gagal (\(result.status))") : result.error
            return
        }
        lastError = nil
        var found = PortParser.listening(result.text)
        let pids = Array(Set(found.map(\.pid))).map(String.init).joined(separator: ",")
        if !pids.isEmpty {
            async let ps = Shell.run("/bin/ps", ["-o", "pid=,command=", "-p", pids], timeout: 5)
            async let cwd = Shell.run("/usr/sbin/lsof", ["-a", "-d", "cwd", "-p", pids, "-Fpn"], timeout: 5)
            let (lines, folders) = await (PortParser.commandLines(ps.text), PortParser.directories(cwd.text))
            for index in found.indices {
                found[index].commandLine = lines[found[index].pid]
                found[index].directory = folders[found[index].pid]
            }
        }
        ports = found
    }

    func port(_ number: Int) -> ListeningPort? {
        ports.first { $0.port == number }
    }

    func openInBrowser(_ port: ListeningPort) {
        NSWorkspace.shared.open(port.url)
    }

    func copyURL(_ port: ListeningPort) {
        AppServices.shared.clipboard.copyText(port.url.absoluteString)
    }

    func revealDirectory(_ port: ListeningPort) {
        guard let directory = port.directory else { return }
        NSWorkspace.shared.activateFileViewerSelecting([directory])
    }

    /// SIGTERM dulu (proses bisa beres-beres); `force` = SIGKILL.
    /// Mengembalikan pesan error, atau nil kalau berhasil.
    @discardableResult
    func stop(_ port: ListeningPort, force: Bool = false) async -> String? {
        if kill(port.pid, force ? SIGKILL : SIGTERM) != 0 {
            let code = errno
            return code == EPERM ? String(localized: "Tidak punya izin menghentikan \(port.displayName) (milik sistem atau user lain).")
                                 : String(cString: strerror(code))
        }
        // Beri waktu proses menutup port sebelum memindai ulang.
        for _ in 0..<10 {
            try? await Task.sleep(for: .milliseconds(300))
            if kill(port.pid, 0) != 0 { break }
        }
        await load()
        return nil
    }

    func isRunning(_ port: ListeningPort) -> Bool {
        kill(port.pid, 0) == 0
    }
}

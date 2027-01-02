//
//  GitService.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Observation

nonisolated struct RepoStatus: Equatable, Sendable {
    let root: URL
    /// nil saat detached HEAD.
    let branch: String?
    let commit: String?
    let changed: Int
    let untracked: Int
    let ahead: Int
    let behind: Int
    let hasUpstream: Bool
    let lastCommitSubject: String?
    let lastCommitDate: Date?

    var name: String { root.lastPathComponent }
    var totalChanges: Int { changed + untracked }
    var branchLabel: String { branch ?? commit.map { "detached @ \($0.prefix(7))" } ?? "detached" }
}

/// Status git dari project yang sedang terbuka di Xcode.
@Observable
final class GitService {
    private(set) var status: RepoStatus?

    @ObservationIgnored private var task: Task<Void, Never>?
    private nonisolated static let xcodeBundleID = "com.apple.dt.Xcode"

    /// Tiap cek menjalankan osascript dan git, dan ikut membangunkan Xcode; saat notch tertutup cukup tiap menit.
    var isVisible = false {
        didSet { if isVisible, !oldValue, task != nil { restart() } }
    }

    nonisolated static func interval(visible: Bool) -> Duration { visible ? .seconds(8) : .seconds(60) }

    func start() {
        guard task == nil else { return }
        restart()
    }

    private func restart() {
        task?.cancel()
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                let interval = Self.interval(visible: self?.isVisible ?? false)
                try? await Task.sleep(for: interval, tolerance: interval / 4)
            }
        }
    }

    func refresh() async {
        // Tanpa Xcode yang jalan, tidak ada "project aktif" untuk ditampilkan.
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: Self.xcodeBundleID).isEmpty,
              let directory = await Self.activeProjectDirectory() else {
            status = nil
            return
        }
        let newStatus = await Self.status(at: directory)
        if newStatus != status { status = newStatus }
    }

    // MARK: - Project aktif

    /// Bertanya ke Xcode lewat AppleScript (izin Automation, diminta sekali).
    /// Kalau ditolak, pakai project yang terakhir dibuka menurut DerivedData.
    private nonisolated static func activeProjectDirectory() async -> URL? {
        let script = """
        tell application id "\(xcodeBundleID)"
            if (count of workspace documents) is 0 then return ""
            return path of active workspace document
        end tell
        """
        let result = await Shell.run("/usr/bin/osascript", ["-e", script])
        let path = result.succeeded && !result.text.isEmpty ? result.text : recentWorkspaceFromDerivedData()
        return path.map { projectDirectory(forWorkspacePath: $0) }
    }

    private nonisolated static func recentWorkspaceFromDerivedData() -> String? {
        let root = URL.homeDirectory.appending(path: "Library/Developer/Xcode/DerivedData")
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return folders
            .compactMap { folder -> (String, Date)? in
                guard let info = NSDictionary(contentsOf: folder.appending(path: "info.plist")),
                      let path = info["WorkspacePath"] as? String,
                      let date = info["LastAccessedDate"] as? Date,
                      FileManager.default.fileExists(atPath: path) else { return nil }
                return (path, date)
            }
            .max { $0.1 < $1.1 }?
            .0
    }

    /// ".../App.xcodeproj/project.xcworkspace" → ".../", "Package.swift" → foldernya.
    nonisolated static func projectDirectory(forWorkspacePath path: String) -> URL {
        var url = URL(filePath: path)
        while ["xcodeproj", "xcworkspace", "swift", "playground"].contains(url.pathExtension) {
            url.deleteLastPathComponent()
        }
        return url
    }

    // MARK: - Git

    private nonisolated static func git(_ directory: URL, _ arguments: [String]) async -> ShellResult {
        // --no-optional-locks: jangan menulis index.lock supaya tidak bentrok dengan git milikmu.
        await Shell.run("/usr/bin/git", ["--no-optional-locks", "-C", directory.path] + arguments)
    }

    private nonisolated static func status(at directory: URL) async -> RepoStatus? {
        let topResult = await git(directory, ["rev-parse", "--show-toplevel"])
        guard topResult.succeeded else { return nil }
        // Repo di home folder (misalnya untuk dotfiles) bukan repo project. Dicek
        // sebelum `git status`, yang kalau tidak akan memindai seluruh home folder.
        let root = URL(filePath: topResult.text).standardizedFileURL
        guard root != URL.homeDirectory.standardizedFileURL else { return nil }

        async let porcelain = git(directory, ["status", "--porcelain=v2", "--branch"])
        async let log = git(directory, ["log", "-1", "--format=%s%x00%ct"])
        let parsed = GitParser.parseStatus(await porcelain.text)
        let (subject, date) = GitParser.parseLastCommit(await log.text)

        return RepoStatus(
            root: root,
            branch: parsed.branch,
            commit: parsed.commit,
            changed: parsed.changed,
            untracked: parsed.untracked,
            ahead: parsed.ahead,
            behind: parsed.behind,
            hasUpstream: parsed.hasUpstream,
            lastCommitSubject: subject,
            lastCommitDate: date
        )
    }
}

nonisolated enum GitParser {
    struct Status: Equatable {
        var branch: String?
        var commit: String?
        var changed = 0
        var untracked = 0
        var ahead = 0
        var behind = 0
        var hasUpstream = false
    }

    /// Format `git status --porcelain=v2 --branch`.
    static func parseStatus(_ output: String) -> Status {
        var status = Status()
        for line in output.split(separator: "\n") {
            if line.hasPrefix("# branch.oid ") {
                let oid = String(line.dropFirst("# branch.oid ".count))
                status.commit = oid == "(initial)" ? nil : oid
            } else if line.hasPrefix("# branch.head ") {
                let head = String(line.dropFirst("# branch.head ".count))
                status.branch = head == "(detached)" ? nil : head
            } else if line.hasPrefix("# branch.upstream ") {
                status.hasUpstream = true
            } else if line.hasPrefix("# branch.ab ") {
                // "# branch.ab +2 -1"
                for part in line.dropFirst("# branch.ab ".count).split(separator: " ") {
                    if part.hasPrefix("+") { status.ahead = Int(part.dropFirst()) ?? 0 }
                    if part.hasPrefix("-") { status.behind = Int(part.dropFirst()) ?? 0 }
                }
            } else if line.hasPrefix("1 ") || line.hasPrefix("2 ") || line.hasPrefix("u ") {
                status.changed += 1
            } else if line.hasPrefix("? ") {
                status.untracked += 1
            }
        }
        return status
    }

    /// Format `git log -1 --format=%s%x00%ct`: subject, NUL, waktu Unix.
    static func parseLastCommit(_ output: String) -> (String?, Date?) {
        let parts = output.split(separator: "\0", omittingEmptySubsequences: false)
        guard parts.count == 2, let seconds = TimeInterval(parts[1]) else { return (nil, nil) }
        return (String(parts[0]), Date(timeIntervalSince1970: seconds))
    }

    private static let mainBranches: Set<String> = ["main", "master", "develop", "dev", "trunk"]

    /// "feature/LOGIN-123-add-otp" → "LOGIN-123 add otp", "fix/crash_on_launch" → "Crash on launch".
    /// Branch utama (main, develop, …) tidak menghasilkan judul.
    static func taskTitle(fromBranch branch: String) -> String? {
        guard !mainBranches.contains(branch.lowercased()),
              let last = branch.split(separator: "/").last else { return nil }

        var words = last.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
        guard !words.isEmpty else { return nil }

        // Kode tiket seperti "LOGIN-123" dipertahankan utuh dan huruf besar.
        var ticket: String?
        if words.count >= 2, words[0].allSatisfy(\.isLetter), Int(words[1]) != nil,
           words[0] == words[0].uppercased() || words[1].count >= 2 {
            ticket = "\(words[0].uppercased())-\(words[1])"
            words.removeFirst(2)
        }

        let rest = words.joined(separator: " ")
        switch (ticket, rest.isEmpty) {
        case (let ticket?, true): return ticket
        case (let ticket?, false): return "\(ticket) \(rest)"
        case (nil, _): return rest.prefix(1).uppercased() + rest.dropFirst()
        }
    }
}

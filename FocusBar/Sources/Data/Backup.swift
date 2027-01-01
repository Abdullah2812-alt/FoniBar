//
//  Backup.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import SwiftData

/// Isi file cadangan. Struct Codable terpisah dari model SwiftData, supaya
/// format file tetap stabil walau model di aplikasi berubah.
nonisolated struct BackupFile: Codable, Equatable, Sendable {
    static let currentVersion = 1

    struct Session: Codable, Equatable, Sendable {
        var startedAt: Date
        var duration: TimeInterval
        var taskTitle: String?
        var distractions: Int
        var branch: String?
    }

    struct Task: Codable, Equatable, Sendable {
        var title: String
        var isDone: Bool
        var createdAt: Date
        var completedAt: Date?
        var focusSeconds: TimeInterval
    }

    struct Build: Codable, Equatable, Sendable {
        var logID: String
        var project: String
        var scheme: String
        var startedAt: Date
        var duration: TimeInterval
        var status: String
        var errors: Int
        var warnings: Int
    }

    var version = currentVersion
    var exportedAt: Date
    var sessions: [Session]
    var tasks: [Task]
    var builds: [Build]
}

struct ImportSummary: Equatable {
    var sessionsAdded = 0
    var tasksAdded = 0
    var buildsAdded = 0
    var skipped = 0

    var added: Int { sessionsAdded + tasksAdded + buildsAdded }

    var text: String {
        String(localized: "\(sessionsAdded) sesi, \(tasksAdded) tugas, \(buildsAdded) build ditambahkan")
            + (skipped > 0 ? String(localized: " · \(skipped) sudah ada, dilewati") : "")
    }
}

enum BackupError: LocalizedError {
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let version):
            String(localized: "File cadangan versi \(version) dibuat oleh Fonibar yang lebih baru.")
        }
    }
}

enum BackupService {
    // MARK: - Ekspor

    static func snapshot(of context: ModelContext, now: Date = .now) throws -> BackupFile {
        let sessions = try context.fetch(FetchDescriptor<FocusSession>(sortBy: [SortDescriptor(\.startedAt)]))
        let tasks = try context.fetch(FetchDescriptor<TaskItem>(sortBy: [SortDescriptor(\.createdAt)]))
        let builds = try context.fetch(FetchDescriptor<BuildRecord>(sortBy: [SortDescriptor(\.startedAt)]))
        return BackupFile(
            exportedAt: now,
            sessions: sessions.map {
                .init(startedAt: $0.startedAt, duration: $0.duration, taskTitle: $0.taskTitle,
                      distractions: $0.distractions, branch: $0.branch)
            },
            tasks: tasks.map {
                .init(title: $0.title, isDone: $0.isDone, createdAt: $0.createdAt,
                      completedAt: $0.completedAt, focusSeconds: $0.focusSeconds)
            },
            builds: builds.map {
                .init(logID: $0.logID, project: $0.project, scheme: $0.scheme, startedAt: $0.startedAt,
                      duration: $0.duration, status: $0.statusRaw, errors: $0.errors, warnings: $0.warnings)
            }
        )
    }

    nonisolated static func encode(_ file: BackupFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(file)
    }

    nonisolated static func decode(_ data: Data) throws -> BackupFile {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let file = try decoder.decode(BackupFile.self, from: data)
        guard file.version <= BackupFile.currentVersion else {
            throw BackupError.unsupportedVersion(file.version)
        }
        return file
    }

    nonisolated static func sessionsCSV(_ sessions: [BackupFile.Session]) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = .current
        var lines = ["mulai,menit,tugas,gangguan,branch"]
        for session in sessions {
            lines.append([
                formatter.string(from: session.startedAt),
                String(format: "%.1f", session.duration / 60),
                csvField(session.taskTitle ?? ""),
                String(session.distractions),
                csvField(session.branch ?? ""),
            ].joined(separator: ","))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Bungkus dengan tanda kutip kalau berisi koma, kutip, atau baris baru.
    nonisolated static func csvField(_ value: String) -> String {
        guard value.contains(where: { $0 == "," || $0 == "\"" || $0.isNewline }) else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    // MARK: - Impor

    /// Menggabungkan isi cadangan ke database. Data yang sudah ada dilewati,
    /// jadi file yang sama aman diimpor berkali-kali.
    @discardableResult
    static func merge(_ file: BackupFile, into context: ModelContext) throws -> ImportSummary {
        var summary = ImportSummary()

        // Sesi dikenali dari waktu mulai + durasi; tugas dari judul + waktu dibuat.
        var sessionKeys = Set(try context.fetch(FetchDescriptor<FocusSession>()).map { key($0.startedAt, $0.duration) })
        for session in file.sessions {
            guard sessionKeys.insert(key(session.startedAt, session.duration)).inserted else {
                summary.skipped += 1
                continue
            }
            context.insert(FocusSession(startedAt: session.startedAt, duration: session.duration,
                                        taskTitle: session.taskTitle, distractions: session.distractions,
                                        branch: session.branch))
            summary.sessionsAdded += 1
        }

        var taskKeys = Set(try context.fetch(FetchDescriptor<TaskItem>()).map { key($0.title, $0.createdAt) })
        for task in file.tasks {
            guard taskKeys.insert(key(task.title, task.createdAt)).inserted else {
                summary.skipped += 1
                continue
            }
            let item = TaskItem(title: task.title)
            item.createdAt = task.createdAt
            item.isDone = task.isDone
            item.completedAt = task.completedAt
            item.focusSeconds = task.focusSeconds
            context.insert(item)
            summary.tasksAdded += 1
        }

        var buildIDs = Set(try context.fetch(FetchDescriptor<BuildRecord>()).map(\.logID))
        for build in file.builds {
            guard buildIDs.insert(build.logID).inserted else {
                summary.skipped += 1
                continue
            }
            let event = BuildEvent(
                id: build.logID, project: build.project, scheme: build.scheme,
                start: build.startedAt, end: build.startedAt.addingTimeInterval(build.duration),
                status: BuildStatus(rawValue: build.status) ?? .succeeded,
                errors: build.errors, warnings: build.warnings
            )
            context.insert(BuildRecord(event))
            summary.buildsAdded += 1
        }

        try context.save()
        return summary
    }

    /// Dibulatkan ke detik: JSON ISO 8601 tidak menyimpan pecahan detik.
    private static func key(_ date: Date, _ duration: TimeInterval) -> String {
        "\(Int(date.timeIntervalSince1970))|\(Int(duration.rounded()))"
    }

    private static func key(_ title: String, _ date: Date) -> String {
        "\(title)|\(Int(date.timeIntervalSince1970))"
    }
}

// MARK: - Cadangan otomatis

extension BackupService {
    static let keepCount = 7

    nonisolated static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "FocusBar/Backups", directoryHint: .isDirectory)
    }

    /// File cadangan otomatis, terbaru di depan.
    nonisolated static func backups(in folder: URL = folder) -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.creationDateKey], options: [.skipsHiddenFiles]
        )) ?? []
        return files
            .filter { $0.pathExtension == "json" }
            .sorted { (dateKey($0), $0.lastPathComponent) > (dateKey($1), $1.lastPathComponent) }
    }

    /// "yyyy-MM-dd" di akhir nama file. Diurutkan per tanggal, bukan per nama, supaya cadangan
    /// lama bernama "FocusBar …" atau "Brim …" tidak dianggap lebih baru daripada "Fonibar …".
    nonisolated static func dateKey(_ url: URL) -> String {
        String(url.deletingPathExtension().lastPathComponent.suffix(10))
    }

    nonisolated static func fileName(for date: Date) -> String {
        "Fonibar \(date.formatted(.iso8601.year().month().day().dateSeparator(.dash))).json"
    }

    nonisolated static func filesToPrune(_ newestFirst: [URL], keep: Int) -> [URL] {
        Array(newestFirst.dropFirst(keep))
    }

    /// Paling banyak satu cadangan per hari. Database kosong tidak dicadangkan,
    /// supaya cadangan yang berisi tidak tergeser oleh file kosong.
    @discardableResult
    static func autoBackupIfNeeded(context: ModelContext, folder: URL = folder, now: Date = .now) throws -> URL? {
        let target = folder.appending(path: fileName(for: now))
        guard !FileManager.default.fileExists(atPath: target.path) else { return nil }

        let file = try snapshot(of: context, now: now)
        guard !(file.sessions.isEmpty && file.tasks.isEmpty && file.builds.isEmpty) else { return nil }

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try encode(file).write(to: target, options: .atomic)

        for old in filesToPrune(backups(in: folder), keep: keepCount) {
            try? FileManager.default.removeItem(at: old)
        }
        return target
    }
}

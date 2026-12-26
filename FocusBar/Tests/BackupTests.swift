//
//  BackupTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import SwiftData
import Testing
@testable import FocusBar

@MainActor
@Suite("Cadangan dan impor")
struct BackupTests {
    /// Database baru di memori untuk setiap test.
    private func makeContext() throws -> ModelContext {
        let container = try ModelContainer(
            for: FocusSession.self, TaskItem.self, BuildRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    private func seed(_ context: ModelContext) {
        let start = Date(timeIntervalSince1970: 1_798_000_000)
        context.insert(FocusSession(startedAt: start, duration: 1500, taskTitle: "Desain, login", distractions: 2, branch: "feature/login"))
        let task = TaskItem(title: "Review PR")
        task.createdAt = start
        task.setDone(true)
        context.insert(task)
        context.insert(BuildRecord(BuildEvent(id: "LOG-1", project: "App", scheme: "App", start: start,
                                              end: start.addingTimeInterval(42), status: .failed, errors: 3, warnings: 1)))
        try? context.save()
    }

    @Test("Ekspor lalu impor ke database kosong menghasilkan data yang sama")
    func roundTrip() throws {
        let source = try makeContext()
        seed(source)
        let data = try BackupService.encode(BackupService.snapshot(of: source))

        let target = try makeContext()
        let summary = try BackupService.merge(BackupService.decode(data), into: target)
        #expect(summary == ImportSummary(sessionsAdded: 1, tasksAdded: 1, buildsAdded: 1, skipped: 0))

        let session = try #require(try target.fetch(FetchDescriptor<FocusSession>()).first)
        #expect(session.taskTitle == "Desain, login")
        #expect(session.distractions == 2)
        #expect(session.branch == "feature/login")

        let task = try #require(try target.fetch(FetchDescriptor<TaskItem>()).first)
        #expect(task.isDone)
        #expect(task.completedAt != nil)

        let build = try #require(try target.fetch(FetchDescriptor<BuildRecord>()).first)
        #expect(build.status == .failed)
        #expect(build.errors == 3)
    }

    @Test("Impor file yang sama dua kali tidak membuat duplikat")
    func importIsIdempotent() throws {
        let context = try makeContext()
        seed(context)
        let file = try BackupService.decode(BackupService.encode(BackupService.snapshot(of: context)))

        let summary = try BackupService.merge(file, into: context)
        #expect(summary.added == 0)
        #expect(summary.skipped == 3)
        #expect(try context.fetchCount(FetchDescriptor<FocusSession>()) == 1)
    }

    @Test("Versi file lebih baru ditolak")
    func rejectsNewerVersion() throws {
        var file = BackupFile(exportedAt: .now, sessions: [], tasks: [], builds: [])
        file.version = 99
        let data = try BackupService.encode(file)
        #expect(throws: BackupError.self) { try BackupService.decode(data) }
    }

    @Test("CSV aman untuk koma dan tanda kutip")
    func csv() {
        #expect(BackupService.csvField("biasa") == "biasa")
        #expect(BackupService.csvField("Desain, login") == "\"Desain, login\"")
        #expect(BackupService.csvField("kata \"kunci\"") == "\"kata \"\"kunci\"\"\"")

        let session = BackupFile.Session(startedAt: .now, duration: 1500, taskTitle: "A, B", distractions: 1, branch: nil)
        let lines = BackupService.sessionsCSV([session]).split(separator: "\n")
        #expect(lines.first == "mulai,menit,tugas,gangguan,branch")
        #expect(lines.last?.hasSuffix(",25.0,\"A, B\",1,") == true)
    }

    @Test("Cadangan otomatis: sekali sehari, tidak untuk database kosong, simpan 7 terakhir")
    func autoBackup() throws {
        let folder = URL.temporaryDirectory.appending(path: "FocusBarBackupTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }

        let empty = try makeContext()
        #expect(try BackupService.autoBackupIfNeeded(context: empty, folder: folder) == nil)

        let context = try makeContext()
        seed(context)
        let day: TimeInterval = 86_400
        let base = Date(timeIntervalSince1970: 1_798_000_000)
        for offset in 0..<10 {
            try BackupService.autoBackupIfNeeded(context: context, folder: folder, now: base.addingTimeInterval(Double(offset) * day))
        }
        // Hari yang sama dua kali: tidak menulis file baru.
        #expect(try BackupService.autoBackupIfNeeded(context: context, folder: folder, now: base.addingTimeInterval(9 * day)) == nil)

        let files = BackupService.backups(in: folder)
        #expect(files.count == 7)
        #expect(files.first?.lastPathComponent == BackupService.fileName(for: base.addingTimeInterval(9 * day)))
    }

    @Test("Cadangan lama bernama FocusBar/Brim tidak menggeser cadangan Fonibar yang lebih baru")
    func oldNamesSortByDate() throws {
        let folder = URL.temporaryDirectory.appending(path: "FocusBarBackupTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for day in 1...7 {
            let old = day.isMultiple(of: 2) ? "Brim" : "FocusBar"
            try Data("{}".utf8).write(to: folder.appending(path: String(format: "\(old) 2026-12-%02d.json", day)))
        }

        let context = try makeContext()
        seed(context)
        let now = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 12)))
        let created = try #require(try BackupService.autoBackupIfNeeded(context: context, folder: folder, now: now))

        let files = BackupService.backups(in: folder).map(\.lastPathComponent)
        #expect(FileManager.default.fileExists(atPath: created.path))
        #expect(files.first == "Fonibar 2026-12-26.json")
        #expect(files.count == 7)
        #expect(!files.contains("FocusBar 2026-12-01.json"))
    }
}

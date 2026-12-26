//
//  WidgetSnapshot.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

/// Dikompilasi di app dan widget; keduanya bertukar data lewat JSON di App Group.
nonisolated struct WidgetSnapshot: Codable, Equatable, Sendable {
    enum Phase: String, Codable, Sendable { case focus, rest }
    enum State: String, Codable, Sendable { case idle, running, paused }

    var phase: Phase
    var state: State
    /// Saat berjalan: kapan sesi selesai. Widget menghitung mundur sendiri dari sini.
    var endDate: Date?
    /// Sisa waktu saat dijeda atau diam. Saat berjalan selalu 0, supaya snapshot
    /// tidak "berubah" setiap detik dan memboroskan jatah reload widget.
    var remaining: TimeInterval
    var total: TimeInterval
    var taskTitle: String?
    var todayMinutes: Int
    var goalMinutes: Int
    var streak: Int
    var openTasks: [String]
    var openTaskCount: Int

    static let appGroup = "D3AB7Z9945.app.focusbar"

    static let placeholder = WidgetSnapshot(
        phase: .focus, state: .idle, endDate: nil, remaining: 25 * 60, total: 25 * 60,
        taskTitle: nil, todayMinutes: 75, goalMinutes: 120, streak: 3,
        openTasks: ["Review PR login", "Perbaiki crash transfer", "Update README"], openTaskCount: 5
    )

    var goalProgress: Double {
        goalMinutes > 0 ? min(1, Double(todayMinutes) / Double(goalMinutes)) : 0
    }

    var formattedRemaining: String {
        let seconds = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    static func make(phase: Phase, state: State, remaining: TimeInterval, total: TimeInterval,
                     now: Date, taskTitle: String?, todayMinutes: Int, goalMinutes: Int,
                     streak: Int, openTasks: [String], openTaskCount: Int? = nil) -> WidgetSnapshot {
        let running = state == .running
        let end = running ? Date(timeIntervalSinceReferenceDate: (now.timeIntervalSinceReferenceDate + remaining).rounded()) : nil
        return WidgetSnapshot(
            phase: phase, state: state, endDate: end, remaining: running ? 0 : remaining, total: total,
            taskTitle: taskTitle, todayMinutes: todayMinutes, goalMinutes: goalMinutes, streak: streak,
            openTasks: Array(openTasks.prefix(3)), openTaskCount: openTaskCount ?? openTasks.count
        )
    }

    // MARK: - Penyimpanan

    static var fileURL: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroup)?
            .appending(path: "widget.json")
    }

    static func load() -> WidgetSnapshot? {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    func save() throws {
        guard let url = Self.fileURL else { return }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Self.encoder.encode(self).write(to: url, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

//
//  BuildLog.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import SwiftData

nonisolated enum BuildStatus: String, Sendable, Codable {
    case succeeded, failed, cancelled

    var title: String {
        switch self {
        case .succeeded: "Berhasil"
        case .failed: String(localized: "Gagal")
        case .cancelled: "Dibatalkan"
        }
    }

    var symbol: String {
        switch self {
        case .succeeded: "checkmark.circle.fill"
        case .failed: "xmark.octagon.fill"
        case .cancelled: "stop.circle.fill"
        }
    }
}

nonisolated struct BuildEvent: Identifiable, Hashable, Sendable {
    let id: String
    let project: String
    let scheme: String
    let start: Date
    let end: Date
    let status: BuildStatus
    let errors: Int
    let warnings: Int

    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
}

/// Riwayat build disimpan sendiri, karena Xcode hanya menyimpan
/// sekitar 10 log terakhir per project.
@Model
final class BuildRecord {
    @Attribute(.unique) var logID: String
    var project: String
    var scheme: String
    var startedAt: Date
    var duration: TimeInterval
    var statusRaw: String
    var errors: Int
    var warnings: Int

    var status: BuildStatus { BuildStatus(rawValue: statusRaw) ?? .succeeded }

    init(_ event: BuildEvent) {
        logID = event.id
        project = event.project
        scheme = event.scheme
        startedAt = event.start
        duration = event.duration
        statusRaw = event.status.rawValue
        errors = event.errors
        warnings = event.warnings
    }

    var event: BuildEvent {
        BuildEvent(id: logID, project: project, scheme: scheme, start: startedAt,
                   end: startedAt.addingTimeInterval(duration), status: status,
                   errors: errors, warnings: warnings)
    }
}

/// Membaca `Logs/Build/LogStoreManifest.plist` di folder DerivedData.
nonisolated enum BuildLogParser {
    static func parse(manifest data: Data, fallbackProject: String) -> [BuildEvent] {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let logs = plist["logs"] as? [String: [String: Any]] else { return [] }

        return logs.compactMap { id, log in
            guard let started = log["timeStartedRecording"] as? Double,
                  let stopped = log["timeStoppedRecording"] as? Double,
                  (log["domainType"] as? String)?.hasSuffix("BuildLog") ?? true else { return nil }

            // "Clean FocusBar" juga tercatat di sini, tapi bukan build.
            let title = log["title"] as? String ?? ""
            guard !title.hasPrefix("Clean") else { return nil }

            let observable = log["primaryObservable"] as? [String: Any] ?? [:]
            let errors = observable["totalNumberOfErrors"] as? Int ?? 0
            let warnings = observable["totalNumberOfWarnings"] as? Int ?? 0
            let status = status(code: observable["highLevelStatus"] as? String, errors: errors)

            return BuildEvent(
                id: id,
                project: projectName(log["schemeIdentifier-containerName"] as? String) ?? fallbackProject,
                scheme: log["schemeIdentifier-schemeName"] as? String ?? title.replacingOccurrences(of: "Build ", with: ""),
                // Xcode menyimpan waktu sebagai detik sejak 1 Januari 2001.
                start: Date(timeIntervalSinceReferenceDate: started),
                end: Date(timeIntervalSinceReferenceDate: stopped),
                status: status,
                errors: errors,
                warnings: warnings
            )
        }
        .sorted { $0.end < $1.end }
    }

    /// "S" = sukses, "W" = sukses dengan warning, "E" = error. Kode lain dianggap dibatalkan.
    static func status(code: String?, errors: Int) -> BuildStatus {
        if errors > 0 || code == "E" { return .failed }
        switch code {
        case "S", "W", nil: return .succeeded
        default: return .cancelled
        }
    }

    /// "FocusBar project" / "App workspace" → "FocusBar" / "App".
    static func projectName(_ container: String?) -> String? {
        guard let container, !container.isEmpty else { return nil }
        for suffix in [" project", " workspace"] where container.hasSuffix(suffix) {
            return String(container.dropLast(suffix.count))
        }
        return container
    }
}

struct BuildStats {
    let builds: [BuildEvent]
    var calendar = Calendar.current
    var now = Date.now

    func builds(onDayOf date: Date) -> [BuildEvent] {
        builds.filter { calendar.isDate($0.start, inSameDayAs: date) }
    }

    var today: [BuildEvent] { builds(onDayOf: now) }

    var thisWeek: [BuildEvent] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return [] }
        return builds.filter { week.contains($0.start) }
    }

    func totalSeconds(_ builds: [BuildEvent]) -> TimeInterval {
        builds.reduce(0) { $0 + $1.duration }
    }

    func failureCount(_ builds: [BuildEvent]) -> Int {
        builds.filter { $0.status == .failed }.count
    }

    func averageSeconds(_ builds: [BuildEvent]) -> TimeInterval {
        builds.isEmpty ? 0 : totalSeconds(builds) / Double(builds.count)
    }

    /// Menit build per hari untuk N hari terakhir, termasuk hari tanpa build.
    func lastDays(_ count: Int) -> [DayStat] {
        let today = calendar.startOfDay(for: now)
        return (0..<count).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let seconds = totalSeconds(builds(onDayOf: day))
            return DayStat(day: day, minutes: Int((seconds / 60).rounded()))
        }
    }

    struct ProjectTotal: Identifiable, Equatable {
        let project: String
        let seconds: TimeInterval
        let count: Int
        var id: String { project }
    }

    func byProject(_ builds: [BuildEvent]) -> [ProjectTotal] {
        var totals: [String: (TimeInterval, Int)] = [:]
        for build in builds {
            let current = totals[build.project, default: (0, 0)]
            totals[build.project] = (current.0 + build.duration, current.1 + 1)
        }
        return totals
            .map { ProjectTotal(project: $0.key, seconds: $0.value.0, count: $0.value.1) }
            .sorted { $0.seconds > $1.seconds }
    }
}

extension TimeInterval {
    /// Durasi build dengan presisi detik: "42d", "1m 05d", "1j 3m".
    nonisolated var buildDuration: String {
        let total = Int(self.rounded())
        if total < 60 { return "\(total)d" }
        if total < 3_600 { return String(format: "%dm %02dd", total / 60, total % 60) }
        return "\(total / 3_600)j \((total % 3_600) / 60)m"
    }
}

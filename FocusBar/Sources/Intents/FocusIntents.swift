//
//  FocusIntents.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppIntents
import SwiftData

// Protokol AppIntent tidak terikat MainActor: struct-nya `nonisolated`, hanya `perform()` di MainActor.

struct StartFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Mulai Fokus"
    static let description = IntentDescription("Mulai sesi fokus di Fonibar, opsional untuk satu tugas.")

    @Parameter(title: "Durasi (menit)", inclusiveRange: (1, 180))
    var minutes: Int?

    @Parameter(title: "Tugas")
    var taskTitle: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Mulai fokus \(\.$minutes) menit untuk \(\.$taskTitle)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let services = AppServices.shared
        let timer = services.timer

        if let title = taskTitle?.trimmingCharacters(in: .whitespaces), !title.isEmpty {
            timer.focusTask = TaskLookup.openTask(titled: title, in: services.container.mainContext)
        }
        timer.startFocus(minutes: minutes)

        let duration = minutes ?? Preferences.focusMinutes
        if let task = timer.focusTask {
            return .result(dialog: "Fokus \(duration) menit untuk \"\(task.title)\" dimulai.")
        }
        return .result(dialog: "Fokus \(duration) menit dimulai.")
    }
}

struct ToggleFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Jeda atau Lanjutkan Fokus"
    static let description = IntentDescription("Jeda timer yang sedang jalan, atau lanjutkan yang sedang dijeda.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let timer = AppServices.shared.timer
        switch timer.state {
        case .running:
            timer.pause()
            return .result(dialog: "Timer dijeda di \(timer.formattedRemaining).")
        case .paused:
            timer.start()
            return .result(dialog: "Timer dilanjutkan, sisa \(timer.formattedRemaining).")
        case .idle:
            timer.startFocus()
            return .result(dialog: "Sesi fokus \(Preferences.focusMinutes) menit dimulai.")
        }
    }
}

struct StopFocusIntent: AppIntent {
    static let title: LocalizedStringResource = "Hentikan Fokus"
    static let description = IntentDescription("Hentikan dan reset timer. Sesi yang belum selesai tidak dicatat.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let timer = AppServices.shared.timer
        guard timer.state != .idle else {
            return .result(dialog: "Tidak ada timer yang sedang jalan.")
        }
        timer.reset()
        return .result(dialog: "Timer dihentikan.")
    }
}

struct AddTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Tambah Tugas"
    static let description = IntentDescription("Tambahkan tugas baru ke Fonibar.")

    @Parameter(title: "Tugas", requestValueDialog: "Tugas apa yang mau ditambahkan?")
    var title: String

    static var parameterSummary: some ParameterSummary {
        Summary("Tambah tugas \(\.$title)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let text = title.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else {
            return .result(dialog: "Judul tugas masih kosong.")
        }
        let context = AppServices.shared.container.mainContext
        context.insert(TaskItem(title: text))
        try context.save()
        return .result(dialog: "\"\(text)\" ditambahkan ke tugas.")
    }
}

struct FocusStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "Status Fokus"
    static let description = IntentDescription("Sisa waktu sesi saat ini dan progress target harian.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let services = AppServices.shared
        let timer = services.timer
        let today = TaskLookup.todayFocusMinutes(in: services.container.mainContext)
        let goal = Preferences.dailyGoalMinutes

        let status: String
        switch timer.state {
        case .idle:
            status = String(localized: "Tidak ada sesi aktif. Hari ini \(today) dari \(goal) menit.")
        case .running, .paused:
            let paused = timer.state == .paused ? String(localized: " (dijeda)") : ""
            let task = timer.focusTask.map { String(localized: " untuk \"\($0.title)\"") } ?? ""
            status = String(localized: "\(timer.phase.title) \(timer.formattedRemaining) tersisa\(task)\(paused). Hari ini \(today) dari \(goal) menit.")
        }
        return .result(value: status, dialog: "\(status)")
    }
}

enum TaskLookup {
    /// Cari tugas yang belum selesai dengan judul sama; kalau tidak ada, buat baru.
    static func openTask(titled title: String, in context: ModelContext) -> TaskItem {
        let descriptor = FetchDescriptor<TaskItem>(predicate: #Predicate { !$0.isDone })
        let open = (try? context.fetch(descriptor)) ?? []
        if let match = open.first(where: { $0.title.localizedCaseInsensitiveCompare(title) == .orderedSame }) {
            return match
        }
        let task = TaskItem(title: title)
        context.insert(task)
        try? context.save()
        return task
    }

    static func todayFocusMinutes(in context: ModelContext) -> Int {
        let start = Calendar.current.startOfDay(for: .now)
        let descriptor = FetchDescriptor<FocusSession>(predicate: #Predicate { $0.startedAt >= start })
        let sessions = (try? context.fetch(descriptor)) ?? []
        return Int(sessions.reduce(0) { $0 + $1.duration } / 60)
    }
}

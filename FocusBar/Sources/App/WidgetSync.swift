//
//  WidgetSync.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import SwiftData
import WidgetKit

/// Menulis `WidgetSnapshot` ke App Group dan meminta widget dimuat ulang,
/// hanya kalau isinya benar-benar berubah (WidgetKit membatasi jumlah reload).
@MainActor
final class WidgetSync {
    private let timer: FocusTimer
    private let container: ModelContainer
    private var last: WidgetSnapshot?
    private var pending: Task<Void, Never>?
    private var observers: [NSObjectProtocol] = []

    init(timer: FocusTimer, container: ModelContainer) {
        self.timer = timer
        self.container = container
    }

    func start() {
        observeTimer()
        // Tugas & sesi disimpan dari banyak tempat (notch, Quick Capture, Intents).
        observers.append(NotificationCenter.default.addObserver(
            forName: ModelContext.didSave, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.schedule() }
        })
        // Statistik "hari ini" berganti saat tengah malam; cek tiap 15 menit sudah cukup.
        Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15 * 60))
                self?.schedule()
            }
        }
        schedule()
    }

    private func observeTimer() {
        withObservationTracking {
            _ = timer.state
            _ = timer.phase
            _ = timer.total
            _ = timer.focusTask
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.schedule()
                self?.observeTimer()
            }
        }
    }

    /// Beberapa perubahan beruntun (misal simpan sesi + ganti fase) digabung jadi satu tulis.
    private func schedule() {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.write()
        }
    }

    private func write() {
        let snapshot = makeSnapshot()
        guard snapshot != last else { return }
        do {
            try snapshot.save()
            last = snapshot
            WidgetCenter.shared.reloadTimelines(ofKind: "FocusBarWidget")
        } catch {
            // Container App Group tidak tersedia (misal build tanpa entitlement); widget tetap pakai placeholder.
        }
    }

    private func makeSnapshot(now: Date = .now) -> WidgetSnapshot {
        let context = container.mainContext
        let sessions = (try? context.fetch(FetchDescriptor<FocusSession>())) ?? []
        let stats = FocusStats(sessions: sessions, now: now)
        let openPredicate = #Predicate<TaskItem> { !$0.isDone }
        var tasks = FetchDescriptor<TaskItem>(
            predicate: openPredicate,
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        tasks.fetchLimit = 3
        let open = ((try? context.fetch(tasks)) ?? []).map(\.title)
        let openCount = (try? context.fetchCount(FetchDescriptor<TaskItem>(predicate: openPredicate))) ?? open.count

        let state: WidgetSnapshot.State = switch timer.state {
        case .idle: .idle
        case .running: .running
        case .paused: .paused
        }
        return WidgetSnapshot.make(
            phase: timer.phase == .focus ? .focus : .rest,
            state: state,
            remaining: timer.remaining,
            total: timer.total,
            now: now,
            taskTitle: timer.focusTask?.title,
            todayMinutes: stats.today,
            goalMinutes: Preferences.dailyGoalMinutes,
            streak: stats.streak,
            openTasks: open,
            openTaskCount: openCount
        )
    }
}

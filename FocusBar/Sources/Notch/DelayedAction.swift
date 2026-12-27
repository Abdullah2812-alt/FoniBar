//
//  DelayedAction.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

/// Menjalankan aksi setelah jeda. Jadwal baru diabaikan selama masih ada yang menunggu,
/// dan `cancel()` selalu mengosongkan jadwal supaya jadwal berikutnya tetap bisa jalan.
final class DelayedAction {
    private var task: Task<Void, Never>?
    private var generation = 0

    var isPending: Bool { task != nil }

    func schedule(after delay: Duration, _ action: @escaping @MainActor () async -> Void) {
        guard task == nil else { return }
        generation += 1
        let mine = generation
        task = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await action()
            if self?.generation == mine { self?.task = nil }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}

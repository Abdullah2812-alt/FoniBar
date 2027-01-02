//
//  IdleMonitor.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import CoreGraphics

final class IdleMonitor {
    var onReturn: ((TimeInterval) -> Void)?

    private let timer: FocusTimer
    private var awaySince: Date?
    private var isLocked = false
    private var loop: Task<Void, Never>?
    private var observers: [(NotificationCenter, NSObjectProtocol)] = []

    init(timer: FocusTimer) {
        self.timer = timer
    }

    func start() {
        loop = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5), tolerance: .seconds(2))
                self?.check()
            }
        }

        let distributed = DistributedNotificationCenter.default()
        observe(distributed, "com.apple.screenIsLocked") { monitor in
            monitor.isLocked = true
            monitor.wentAway(idleFor: 0)
        }
        observe(distributed, "com.apple.screenIsUnlocked") { monitor in
            monitor.isLocked = false
            monitor.cameBack()
        }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.willSleepNotification.rawValue) { monitor in
            monitor.wentAway(idleFor: 0)
        }
    }

    private func observe(_ center: NotificationCenter, _ name: String, handler: @escaping @Sendable @MainActor (IdleMonitor) -> Void) {
        let token = center.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                handler(self)
            }
        }
        observers.append((center, token))
    }

    private var secondsSinceLastInput: TimeInterval {
        guard let anyInput = CGEventType(rawValue: UInt32.max) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    private func check() {
        let idle = secondsSinceLastInput
        if awaySince != nil {
            if !isLocked && idle < 5 { cameBack() }
            return
        }
        let threshold = TimeInterval(Preferences.idlePauseMinutes * 60)
        if threshold > 0 && idle >= threshold {
            wentAway(idleFor: idle)
        }
    }

    private func wentAway(idleFor idle: TimeInterval) {
        guard Preferences.idlePauseMinutes > 0,
              awaySince == nil,
              timer.state == .running,
              timer.phase == .focus else { return }
        awaySince = Date.now.addingTimeInterval(-idle)
        timer.pause(rewindingBy: idle)
    }

    private func cameBack() {
        guard let since = awaySince else { return }
        awaySince = nil
        guard timer.state == .paused else { return }
        onReturn?(Date.now.timeIntervalSince(since))
    }
}

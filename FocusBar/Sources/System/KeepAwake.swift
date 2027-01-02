//
//  KeepAwake.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import IOKit.pwr_mgt
import Observation

@Observable
final class KeepAwake {
    private(set) var manualUntil: ManualHold?
    private(set) var focusHold = false

    enum ManualHold: Equatable {
        case indefinitely
        case until(Date)
    }

    var isActive: Bool { manualUntil != nil || focusHold }

    @ObservationIgnored private var assertionID: IOPMAssertionID = 0
    @ObservationIgnored private var expiry: Task<Void, Never>?

    func start(for duration: TimeInterval?) {
        expiry?.cancel()
        if let duration {
            let end = Date.now.addingTimeInterval(duration)
            manualUntil = .until(end)
            expiry = Task { [weak self] in
                try? await Task.sleep(for: .seconds(duration))
                guard !Task.isCancelled else { return }
                self?.stop()
            }
        } else {
            manualUntil = .indefinitely
        }
        apply()
    }

    func stop() {
        expiry?.cancel()
        manualUntil = nil
        apply()
    }

    func setFocusHold(_ hold: Bool) {
        guard hold != focusHold else { return }
        focusHold = hold
        apply()
    }

    func statusText(now: Date = .now) -> String {
        switch manualUntil {
        case .indefinitely: String(localized: "sampai dimatikan")
        case .until(let end): String(localized: "\(max(0, end.timeIntervalSince(now)).shortDuration) lagi")
        case nil: focusHold ? String(localized: "selama sesi fokus") : String(localized: "mati")
        }
    }

    private func apply() {
        if isActive, assertionID == 0 {
            let reason = String(localized: "Fonibar: jaga Mac tetap menyala") as CFString
            let result = IOPMAssertionCreateWithName(
                kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                reason,
                &assertionID
            )
            if result != kIOReturnSuccess { assertionID = 0 }
        } else if !isActive, assertionID != 0 {
            IOPMAssertionRelease(assertionID)
            assertionID = 0
        }
    }
}

nonisolated enum AwakeDuration {
    static func parse(_ text: String) -> TimeInterval? {
        let lower = text.lowercased()
        guard let match = lower.wholeMatch(of: /(\d{1,4})\s*(m|menit|min|j|jam|h)?/),
              let value = Int(match.1), value > 0 else { return nil }
        let minutes: Int = switch match.2 {
        case "j", "jam", "h": value * 60
        default: value
        }
        return TimeInterval(min(minutes, 24 * 60) * 60)
    }
}

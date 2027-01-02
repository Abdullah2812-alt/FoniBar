//
//  PowerMonitor.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import IOKit.ps
import Observation

nonisolated struct PowerState: Equatable, Sendable {
    var onAC: Bool
    var percent: Int?
    var isCharging: Bool
    var isCharged: Bool

    static func parse(providing: String?, batteries: [[String: Any]]) -> PowerState {
        let battery = batteries.first { ($0[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType }
        var percent: Int?
        if let battery, let current = battery[kIOPSCurrentCapacityKey] as? Int,
           let capacity = battery[kIOPSMaxCapacityKey] as? Int, capacity > 0 {
            percent = min(100, max(0, Int((Double(current) / Double(capacity) * 100).rounded())))
        }
        return PowerState(
            onAC: providing == kIOPSACPowerValue,
            percent: percent,
            isCharging: battery?[kIOPSIsChargingKey] as? Bool ?? false,
            isCharged: battery?[kIOPSIsChargedKey] as? Bool ?? false
        )
    }

    static func pluggedIn(from old: PowerState?, to new: PowerState) -> Bool {
        guard let old, new.percent != nil else { return false }
        return !old.onAC && new.onAC
    }

    static let lowThresholds = [20, 10]

    static func lowBatteryLevel(from old: PowerState?, to new: PowerState) -> Int? {
        guard let old, !new.onAC, let before = old.percent, let now = new.percent else { return nil }
        return lowThresholds.filter { before > $0 && now <= $0 }.min()
    }

    var isFull: Bool { isCharged || percent == 100 }

    var statusText: String {
        if isFull { return String(localized: "Terisi penuh") }
        return isCharging ? String(localized: "Mengisi daya") : String(localized: "Tersambung ke daya")
    }
}

@Observable
final class PowerMonitor {
    private(set) var state: PowerState?
    @ObservationIgnored var onPluggedIn: ((PowerState) -> Void)?
    @ObservationIgnored var onLowBattery: ((PowerState) -> Void)?
    @ObservationIgnored private var source: CFRunLoopSource?

    func start() {
        guard source == nil else { return }
        state = Self.read()
        let context = Unmanaged.passUnretained(self).toOpaque()
        guard let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<PowerMonitor>.fromOpaque(context).takeUnretainedValue().changed()
            }
        }, context)?.takeRetainedValue() else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        self.source = source
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode) }
        source = nil
    }

    private func changed() {
        guard let next = Self.read() else { return }
        let previous = state
        if next != state { state = next }
        if PowerState.pluggedIn(from: previous, to: next) { onPluggedIn?(next) }
        if PowerState.lowBatteryLevel(from: previous, to: next) != nil { onLowBattery?(next) }
    }

    nonisolated static func read() -> PowerState? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else { return nil }
        let providing = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() as String?
        let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] ?? []
        let batteries = list.compactMap {
            IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any]
        }
        return .parse(providing: providing, batteries: batteries)
    }
}

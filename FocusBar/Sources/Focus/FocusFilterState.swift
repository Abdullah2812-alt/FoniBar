//
//  FocusFilterState.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation

nonisolated enum GuardOverride: String, CaseIterable, Sendable {
    case followSettings, on, off
}

nonisolated enum SoundOverride: String, CaseIterable, Sendable {
    case followSettings, off, white, pink, brown

    var sound: AmbientSound? {
        switch self {
        case .followSettings: nil
        case .off: .off
        case .white: .white
        case .pink: .pink
        case .brown: .brown
        }
    }
}

nonisolated struct FocusFilterConfig: Equatable, Sendable {
    var startFocus = false
    var minutes: Int?
    var guardMode: GuardOverride = .followSettings
    var sound: SoundOverride = .followSettings

    var isDefault: Bool { self == FocusFilterConfig() }

    func guardEnabled(preference: Bool) -> Bool {
        switch guardMode {
        case .followSettings: preference
        case .on: true
        case .off: false
        }
    }

    func ambientSound(preference: AmbientSound) -> AmbientSound {
        sound.sound ?? preference
    }

    var summary: String {
        var parts: [String] = []
        if startFocus { parts.append(String(localized: "Mulai fokus \(minutes.map { "\($0) menit" } ?? "otomatis")")) }
        switch guardMode {
        case .followSettings: break
        case .on: parts.append(String(localized: "penjaga fokus nyala"))
        case .off: parts.append(String(localized: "penjaga fokus mati"))
        }
        if let sound = sound.sound { parts.append(sound == .off ? String(localized: "tanpa suara") : sound.title) }
        return parts.isEmpty ? String(localized: "Tidak mengubah apa pun") : parts.joined(separator: " · ")
    }
}

@Observable
final class FocusFilterState {
    private(set) var config = FocusFilterConfig()

    var isActive: Bool { !config.isDefault }

    @discardableResult
    func apply(_ new: FocusFilterConfig, allowAutoStart: Bool, timerIsIdle: Bool) -> Bool {
        let shouldStart = allowAutoStart && new.startFocus && !config.startFocus && timerIsIdle
        config = new
        return shouldStart
    }
}

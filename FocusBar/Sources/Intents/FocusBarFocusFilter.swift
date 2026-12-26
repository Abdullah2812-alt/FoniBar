//
//  FocusBarFocusFilter.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppIntents

/// System Settings → Focus → Focus Filters. `perform()` dipanggil saat Focus menyala
/// (dengan nilai pilihanmu) dan saat mati (dengan nilai default).
struct FocusBarFocusFilter: SetFocusFilterIntent {
    static let title: LocalizedStringResource = "Atur Fonibar"
    static let description = IntentDescription("Mulai sesi fokus dan atur penjaga fokus serta suara latar selama Focus ini menyala.")

    @Parameter(title: "Mulai sesi fokus", default: false)
    var startFocus: Bool

    @Parameter(title: "Durasi (menit)", inclusiveRange: (1, 180))
    var minutes: Int?

    @Parameter(title: "Penjaga fokus", default: .followSettings)
    var guardMode: GuardOverride

    @Parameter(title: "Suara latar", default: .followSettings)
    var sound: SoundOverride

    var config: FocusFilterConfig {
        FocusFilterConfig(startFocus: startFocus, minutes: minutes, guardMode: guardMode, sound: sound)
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "Fonibar", subtitle: "\(config.summary)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        AppServices.shared.applyFocusFilter(config, allowAutoStart: true)
        return .result()
    }
}

extension GuardOverride: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Penjaga fokus"
    static let caseDisplayRepresentations: [GuardOverride: DisplayRepresentation] = [
        .followSettings: "Ikuti pengaturan",
        .on: "Nyalakan",
        .off: "Matikan",
    ]
}

extension SoundOverride: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Suara latar"
    static let caseDisplayRepresentations: [SoundOverride: DisplayRepresentation] = [
        .followSettings: "Ikuti pengaturan",
        .off: "Mati",
        .white: "White noise",
        .pink: "Pink noise",
        .brown: "Brown noise",
    ]
}

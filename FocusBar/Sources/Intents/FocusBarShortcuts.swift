//
//  FocusBarShortcuts.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppIntents

/// Muncul otomatis di Spotlight, Siri, dan Shortcuts. Setiap frasa wajib memuat \(.applicationName).
nonisolated struct FocusBarShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartFocusIntent(),
            phrases: [
                "Mulai fokus di \(.applicationName)",
                "Mulai sesi \(.applicationName)",
                "Start focus in \(.applicationName)",
            ],
            shortTitle: "Mulai Fokus",
            systemImageName: "timer"
        )
        AppShortcut(
            intent: ToggleFocusIntent(),
            phrases: [
                "Jeda \(.applicationName)",
                "Lanjutkan \(.applicationName)",
                "Pause \(.applicationName)",
            ],
            shortTitle: "Jeda / Lanjutkan",
            systemImageName: "playpause.fill"
        )
        AppShortcut(
            intent: StopFocusIntent(),
            phrases: [
                "Hentikan \(.applicationName)",
                "Stop \(.applicationName)",
            ],
            shortTitle: "Hentikan Fokus",
            systemImageName: "stop.fill"
        )
        AppShortcut(
            intent: AddTaskIntent(),
            phrases: [
                "Tambah tugas di \(.applicationName)",
                "Add task in \(.applicationName)",
            ],
            shortTitle: "Tambah Tugas",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: FocusStatusIntent(),
            phrases: [
                "Status \(.applicationName)",
                "Berapa lama lagi di \(.applicationName)",
            ],
            shortTitle: "Status Fokus",
            systemImageName: "chart.bar.xaxis"
        )
    }

    static let shortcutTileColor: ShortcutTileColor = .orange
}

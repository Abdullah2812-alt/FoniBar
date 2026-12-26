//
//  MenuBarIconPolicy.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

nonisolated enum MenuBarIconPolicy {
    /// `bridgeReady`: label menu bar sudah muncul sekali dan meminjamkan `openWindow`/`openSettings` ke AppKit.
    static func isInserted(preference: Bool, notchEnabled: Bool, bridgeReady: Bool) -> Bool {
        preference || !notchEnabled || !bridgeReady
    }

    /// Toggle di Pengaturan hanya boleh dimatikan selama notch menyala.
    static func canHide(notchEnabled: Bool) -> Bool { notchEnabled }
}

//
//  MenuBarIconPolicy.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

nonisolated enum MenuBarIconPolicy {
    static func isInserted(preference: Bool, notchEnabled: Bool, bridgeReady: Bool) -> Bool {
        preference || !notchEnabled || !bridgeReady
    }

    static func canHide(notchEnabled: Bool) -> Bool { notchEnabled }
}

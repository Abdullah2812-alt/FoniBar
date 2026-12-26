//
//  MenuBarIconTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Testing
@testable import FocusBar

@Suite struct MenuBarIconTests {
    @Test func hiddenOnlyWhenChosenNotchOnAndReady() {
        #expect(!MenuBarIconPolicy.isInserted(preference: false, notchEnabled: true, bridgeReady: true))
        #expect(MenuBarIconPolicy.isInserted(preference: true, notchEnabled: true, bridgeReady: true))
    }

    @Test func notchOffForcesIcon() {
        #expect(MenuBarIconPolicy.isInserted(preference: false, notchEnabled: false, bridgeReady: true))
        #expect(!MenuBarIconPolicy.canHide(notchEnabled: false))
        #expect(MenuBarIconPolicy.canHide(notchEnabled: true))
    }

    @Test func iconShownUntilBridgeReady() {
        #expect(MenuBarIconPolicy.isInserted(preference: false, notchEnabled: true, bridgeReady: false))
    }
}

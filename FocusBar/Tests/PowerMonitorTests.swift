//
//  PowerMonitorTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import IOKit.ps
import Testing
@testable import FocusBar

@Suite struct PowerMonitorTests {
    private func battery(current: Int = 82, max: Int = 100, charging: Bool = true, charged: Bool = false) -> [String: Any] {
        [kIOPSTypeKey: kIOPSInternalBatteryType, kIOPSCurrentCapacityKey: current, kIOPSMaxCapacityKey: max,
         kIOPSIsChargingKey: charging, kIOPSIsChargedKey: charged]
    }

    @Test("Membaca persentase dan sumber daya dari IOKit")
    func parse() {
        let state = PowerState.parse(providing: kIOPSACPowerValue, batteries: [battery(current: 41, max: 50)])
        #expect(state == PowerState(onAC: true, percent: 82, isCharging: true, isCharged: false))

        let onBattery = PowerState.parse(providing: kIOPSBatteryPowerValue, batteries: [battery(charging: false)])
        #expect(!onBattery.onAC)
    }

    @Test("Mac tanpa baterai tidak punya persentase")
    func desktop() {
        let state = PowerState.parse(providing: kIOPSACPowerValue, batteries: [])
        #expect(state.percent == nil)
        #expect(!PowerState.pluggedIn(from: PowerState(onAC: false, percent: nil, isCharging: false, isCharged: false), to: state))
    }

    @Test("Hanya perpindahan baterai → charger yang dianggap dicolok")
    func pluggedIn() {
        let battery = PowerState(onAC: false, percent: 60, isCharging: false, isCharged: false)
        let charger = PowerState(onAC: true, percent: 60, isCharging: true, isCharged: false)
        #expect(PowerState.pluggedIn(from: battery, to: charger))
        #expect(!PowerState.pluggedIn(from: charger, to: charger))
        #expect(!PowerState.pluggedIn(from: charger, to: battery))
        // Status pertama saat app dibuka bukan "baru dicolok".
        #expect(!PowerState.pluggedIn(from: nil, to: charger))
    }

    @Test("Teks status: mengisi, tertahan, atau penuh")
    func status() {
        #expect(PowerState(onAC: true, percent: 60, isCharging: true, isCharged: false).statusText == "Mengisi daya")
        #expect(PowerState(onAC: true, percent: 80, isCharging: false, isCharged: false).statusText == "Tersambung ke daya")
        #expect(PowerState(onAC: true, percent: 100, isCharging: false, isCharged: false).statusText == "Terisi penuh")
    }
}

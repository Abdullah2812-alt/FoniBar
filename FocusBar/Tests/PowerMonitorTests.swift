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

@Suite struct LowBatteryTests {
    private func state(_ percent: Int, onAC: Bool = false) -> PowerState {
        PowerState(onAC: onAC, percent: percent, isCharging: onAC, isCharged: false)
    }

    @Test("Peringatan saat turun melewati 20% dan 10%")
    func crossing() {
        #expect(PowerState.lowBatteryLevel(from: state(21), to: state(20)) == 20)
        #expect(PowerState.lowBatteryLevel(from: state(11), to: state(10)) == 10)
        #expect(PowerState.lowBatteryLevel(from: state(20), to: state(19)) == nil)
        #expect(PowerState.lowBatteryLevel(from: state(50), to: state(49)) == nil)
    }

    @Test("Lompatan besar setelah tidur hanya memberi satu peringatan")
    func jump() {
        #expect(PowerState.lowBatteryLevel(from: state(25), to: state(8)) == 10)
    }

    @Test("Tidak memperingatkan saat mengisi, saat naik, atau saat app baru dibuka")
    func quiet() {
        #expect(PowerState.lowBatteryLevel(from: state(21, onAC: true), to: state(20, onAC: true)) == nil)
        #expect(PowerState.lowBatteryLevel(from: state(9), to: state(10)) == nil)
        #expect(PowerState.lowBatteryLevel(from: nil, to: state(5)) == nil)
    }
}

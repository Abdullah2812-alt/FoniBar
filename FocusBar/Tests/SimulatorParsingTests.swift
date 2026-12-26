//
//  SimulatorParsingTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Parsing simctl")
struct SimulatorParsingTests {
    private let devicesJSON = Data("""
    {
      "devices": {
        "com.apple.CoreSimulator.SimRuntime.iOS-18-3": [
          {
            "udid": "AAA", "name": "iPhone 16", "state": "Booted", "isAvailable": true,
            "dataPath": "/tmp/AAA/data", "dataPathSize": 1048576,
            "lastUsedAt": "2026-12-08T04:49:54Z",
            "deviceTypeIdentifier": "com.apple.CoreSimulator.SimDeviceType.iPhone-16"
          },
          {
            "udid": "BBB", "name": "iPad Air", "state": "Shutdown", "isAvailable": true,
            "deviceTypeIdentifier": "com.apple.CoreSimulator.SimDeviceType.iPad-Air-11-inch-M2"
          }
        ],
        "com.apple.CoreSimulator.SimRuntime.iOS-15-5": [
          { "udid": "CCC", "name": "iPhone 8", "state": "Shutdown", "isAvailable": false }
        ]
      }
    }
    """.utf8)

    private let runtimesJSON = Data("""
    { "runtimes": [ { "identifier": "com.apple.CoreSimulator.SimRuntime.iOS-18-3", "name": "iOS 18.3" } ] }
    """.utf8)

    @Test("Membaca device, runtime, dan status")
    func parsesDevices() throws {
        let devices = SimulatorService.parseDevices(devicesJSON, runtimes: runtimesJSON)
        #expect(devices.count == 3)

        let iphone = try #require(devices.first { $0.udid == "AAA" })
        #expect(iphone.isBooted)
        #expect(iphone.runtimeName == "iOS 18.3")
        #expect(iphone.dataSize == 1_048_576)
        #expect(iphone.lastUsedAt != nil)
        #expect(iphone.symbol == "iphone")

        let ipad = try #require(devices.first { $0.udid == "BBB" })
        #expect(ipad.symbol == "ipad")
        #expect(!ipad.isBooted)
    }

    @Test("Runtime yang sudah dihapus tetap punya nama")
    func unavailableRuntimeName() throws {
        let devices = SimulatorService.parseDevices(devicesJSON, runtimes: runtimesJSON)
        let old = try #require(devices.first { $0.udid == "CCC" })
        #expect(!old.isAvailable)
        #expect(old.runtimeName == "iOS 15.5")
    }

    @Test("Nama runtime dari identifier", arguments: [
        ("com.apple.CoreSimulator.SimRuntime.iOS-17-2", "iOS 17.2"),
        ("com.apple.CoreSimulator.SimRuntime.watchOS-11-0", "watchOS 11.0"),
        ("com.apple.CoreSimulator.SimRuntime.xrOS-2-1", "xrOS 2.1"),
    ])
    func runtimeName(identifier: String, expected: String) {
        #expect(SimulatorService.runtimeName(fromIdentifier: identifier) == expected)
    }

    @Test("JSON rusak menghasilkan daftar kosong")
    func invalidJSON() {
        #expect(SimulatorService.parseDevices(Data("bukan json".utf8), runtimes: Data()).isEmpty)
    }

    @Test("Hanya app milik user dari output listapps")
    func parsesApps() {
        let plist = Data("""
        {
            "com.apple.mobilesafari" = {
                ApplicationType = System;
                CFBundleDisplayName = Safari;
            };
            "com.contoh.zeta" = {
                ApplicationType = User;
                CFBundleName = Zeta;
                DataContainer = "file:///tmp/zeta/";
            };
            "com.contoh.alpha" = {
                ApplicationType = User;
                CFBundleDisplayName = Alpha;
            };
        }
        """.utf8)
        let apps = SimulatorService.parseApps(plist)
        #expect(apps.map(\.name) == ["Alpha", "Zeta"])
        #expect(apps.last?.dataContainer?.path == "/tmp/zeta")
    }
}

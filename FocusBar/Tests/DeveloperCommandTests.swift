//
//  DeveloperCommandTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Perintah developer Quick Capture")
struct DeveloperCommandTests {
    @Test("Perintah simulator", arguments: [
        ("sim dark", Command.simulator(.appearance(dark: true))),
        ("SIM Light", .simulator(.appearance(dark: false))),
        ("sim 941", .simulator(.statusBar)),
        ("sim reset", .simulator(.resetStatusBar)),
        ("sim shot", .simulator(.screenshot)),
        ("sim off", .simulator(.shutdown)),
        ("sim boot", .simulator(.boot(query: ""))),
        ("sim boot iPhone 16 Pro", .simulator(.boot(query: "iPhone 16 Pro"))),
        ("sim url myapp://Profile/42", .simulator(.openURL("myapp://Profile/42"))),
    ])
    func simulator(text: String, expected: Command) {
        #expect(Command(text) == expected)
    }

    @Test("Perintah belum lengkap tidak dijalankan")
    func incomplete() {
        guard case .incomplete = Command("sim") else {
            Issue.record("\"sim\" seharusnya belum lengkap")
            return
        }
        guard case .incomplete = Command("sim url") else {
            Issue.record("\"sim url\" seharusnya belum lengkap")
            return
        }
    }

    @Test("Kalimat biasa yang diawali 'sim' tetap jadi tugas", arguments: ["sim card baru", "sim dark mode rusak", "simpan file"])
    func simulatorLookalikes(text: String) {
        #expect(Command(text) == .task(text))
    }

    @Test("Membuka halaman Dashboard")
    func dashboard() {
        #expect(Command("dashboard") == .dashboard(nil))
        #expect(Command("buka build") == .dashboard(.builds))
        #expect(Command("Buka Simulator") == .dashboard(.simulators))
        #expect(Command("buka penyimpanan") == .dashboard(.storage))
        #expect(Command("buka pintu") == .task("buka pintu"))
        #expect(Command("buka build besok") == .task("buka build besok"))
    }

    @Test("Saran mengikuti awalan yang diketik")
    func suggestions() {
        #expect(CommandSuggestion.matching("").isEmpty)
        #expect(CommandSuggestion.matching("sim d").map(\.template) == ["sim dark"])
        #expect(CommandSuggestion.matching("buka s").map(\.template) == ["buka simulator", "buka statistik"])
        // Sudah persis sebuah perintah: saran tidak perlu tampil lagi.
        #expect(CommandSuggestion.matching("sim dark").isEmpty)
        #expect(CommandSuggestion.matching("sim url").isEmpty)
        #expect(CommandSuggestion.matching("beli kopi").isEmpty)
    }
}

@Suite("Mencocokkan nama simulator")
struct SimulatorMatchTests {
    private func device(_ name: String, runtime: String, available: Bool = true, used: TimeInterval? = nil) -> SimDevice {
        SimDevice(udid: "\(name)-\(runtime)", name: name, runtimeID: runtime, runtimeName: runtime,
                  state: "Shutdown", isAvailable: available, dataPath: nil, dataSize: nil,
                  lastUsedAt: used.map { Date(timeIntervalSinceReferenceDate: $0) }, deviceTypeID: "")
    }

    private var devices: [SimDevice] {
        [
            device("iPhone 16", runtime: "iOS 18.3", used: 100),
            device("iPhone 16 Pro", runtime: "iOS 18.3", used: 300),
            device("iPhone 16 Pro", runtime: "iOS 26.2", used: 50),
            device("iPhone 16 Pro Max", runtime: "iOS 26.2"),
            device("iPhone 8", runtime: "iOS 15.5", available: false, used: 999),
        ]
    }

    @Test("Semua kata harus ada; versi iOS terbaru menang")
    func partialMatch() {
        let match = SimulatorService.bestMatch(for: "16 pro", in: devices)
        #expect(match?.name == "iPhone 16 Pro")
        #expect(match?.runtimeName == "iOS 26.2")
    }

    @Test("Nama persis sama diutamakan daripada nama yang lebih panjang")
    func exactName() {
        #expect(SimulatorService.bestMatch(for: "iphone 16", in: devices)?.name == "iPhone 16")
    }

    @Test("Tanpa query: yang terakhir dipakai, tapi tidak yang tidak tersedia")
    func emptyQuery() {
        let match = SimulatorService.bestMatch(for: "", in: devices)
        #expect(match?.name == "iPhone 16 Pro")
        #expect(match?.runtimeName == "iOS 18.3")
    }

    @Test("Tidak ada yang cocok")
    func noMatch() {
        #expect(SimulatorService.bestMatch(for: "ipad", in: devices) == nil)
        #expect(SimulatorService.bestMatch(for: "iphone 8", in: devices) == nil)
    }
}

//
//  SimulatorService.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Observation

nonisolated struct SimDevice: Identifiable, Hashable, Sendable {
    let udid: String
    let name: String
    let runtimeID: String
    let runtimeName: String
    let state: String
    let isAvailable: Bool
    let dataPath: String?
    let dataSize: Int64?
    let lastUsedAt: Date?
    let deviceTypeID: String

    var id: String { udid }
    var isBooted: Bool { state == "Booted" }

    var symbol: String {
        let type = deviceTypeID.lowercased()
        if type.contains("ipad") { return "ipad" }
        if type.contains("watch") { return "applewatch" }
        if type.contains("tv") { return "appletv" }
        if type.contains("vision") { return "visionpro" }
        return "iphone"
    }
}

nonisolated struct SimApp: Identifiable, Hashable, Sendable {
    let bundleID: String
    let name: String
    let dataContainer: URL?
    var id: String { bundleID }
}

@Observable
final class SimulatorService {
    private(set) var devices: [SimDevice] = []
    private(set) var lastError: String?
    private(set) var recordingUDID: String?

    @ObservationIgnored private var recorder: Process?
    @ObservationIgnored private var recordingURL: URL?

    func refresh() async {
        devices = await Self.fetchDevices()
    }

    func clearError() {
        lastError = nil
    }

    // MARK: - Status

    func boot(_ device: SimDevice) async {
        if await run(["simctl", "boot", device.udid]) {
            await showInSimulatorApp(device)
        }
        await refresh()
    }

    func shutdown(_ device: SimDevice) async {
        await stopRecording()
        await run(["simctl", "shutdown", device.udid])
        await refresh()
    }

    func showInSimulatorApp(_ device: SimDevice) async {
        _ = await Shell.run("/usr/bin/open", ["-a", "Simulator", "--args", "-CurrentDeviceUDID", device.udid])
    }

    /// Menghapus semua app dan data; simulator harus mati dulu.
    func erase(_ device: SimDevice) async {
        if device.isBooted {
            await run(["simctl", "shutdown", device.udid])
        }
        await run(["simctl", "erase", device.udid])
        await refresh()
    }

    func delete(_ device: SimDevice) async {
        await run(["simctl", "delete", device.udid])
        await refresh()
    }

    func deleteUnavailable() async {
        await run(["simctl", "delete", "unavailable"])
        await refresh()
    }

    // MARK: - Tampilan

    func isDarkMode(_ device: SimDevice) async -> Bool {
        await Shell.xcrun(["simctl", "ui", device.udid, "appearance"]).text == "dark"
    }

    func setDarkMode(_ dark: Bool, on device: SimDevice) async {
        await run(["simctl", "ui", device.udid, "appearance", dark ? "dark" : "light"])
    }

    /// Status bar rapi ala screenshot App Store: 9:41, sinyal & baterai penuh.
    func applyScreenshotStatusBar(_ device: SimDevice) async {
        await run([
            "simctl", "status_bar", device.udid, "override",
            "--time", "9:41",
            "--dataNetwork", "wifi", "--wifiMode", "active", "--wifiBars", "3",
            "--cellularMode", "active", "--cellularBars", "4",
            "--batteryState", "charged", "--batteryLevel", "100",
        ])
    }

    func clearStatusBar(_ device: SimDevice) async {
        await run(["simctl", "status_bar", device.udid, "clear"])
    }

    // MARK: - Tangkapan layar & video

    func screenshot(_ device: SimDevice) async {
        let url = desktopFile(for: device, extension: "png")
        if await run(["simctl", "io", device.udid, "screenshot", url.path]) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    /// Rekaman berjalan sebagai proses terpisah sampai dihentikan dengan SIGINT,
    /// supaya simctl sempat menutup file video dengan benar.
    func startRecording(_ device: SimDevice) {
        guard recorder == nil else { return }
        let url = desktopFile(for: device, extension: "mov")
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/xcrun")
        process.arguments = ["simctl", "io", device.udid, "recordVideo", "--force", url.path]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            recorder = process
            recordingURL = url
            recordingUDID = device.udid
        } catch {
            lastError = String(localized: "Gagal mulai merekam: \(error.localizedDescription)")
        }
    }

    func stopRecording() async {
        guard let recorder else { return }
        recorder.interrupt()
        // Tunggu simctl selesai menulis file tanpa memblokir main thread.
        await Task.detached { recorder.waitUntilExit() }.value
        self.recorder = nil
        recordingUDID = nil
        if let recordingURL {
            NSWorkspace.shared.activateFileViewerSelecting([recordingURL])
        }
        recordingURL = nil
    }

    private func desktopFile(for device: SimDevice, extension ext: String) -> URL {
        let stamp = Date.now.formatted(.iso8601.year().month().day().time(includingFractionalSeconds: false))
            .replacingOccurrences(of: ":", with: ".")
        return URL.desktopDirectory.appending(path: "\(device.name) \(stamp).\(ext)")
    }

    // MARK: - App & URL

    func openURL(_ text: String, on device: SimDevice) async {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        await run(["simctl", "openurl", device.udid, trimmed])
    }

    /// App yang dipasang user (bukan app bawaan) di simulator yang menyala.
    func apps(on device: SimDevice) async -> [SimApp] {
        let result = await Shell.xcrun(["simctl", "listapps", device.udid])
        guard result.succeeded else { return [] }
        return Self.parseApps(result.output)
    }

    func launch(_ app: SimApp, on device: SimDevice) async {
        await run(["simctl", "launch", device.udid, app.bundleID])
    }

    func openDataContainer(_ app: SimApp, on device: SimDevice) async {
        if let url = app.dataContainer {
            NSWorkspace.shared.open(url)
            return
        }
        let result = await Shell.xcrun(["simctl", "get_app_container", device.udid, app.bundleID, "data"])
        if result.succeeded {
            NSWorkspace.shared.open(URL(filePath: result.text))
        } else {
            lastError = result.error
        }
    }

    /// Kirim push notification lokal; payload dikirim lewat stdin ("-").
    @discardableResult
    func push(_ payload: String, to app: SimApp, on device: SimDevice) async -> Bool {
        guard let data = payload.data(using: .utf8),
              (try? JSONSerialization.jsonObject(with: data)) != nil else {
            lastError = String(localized: "Payload bukan JSON yang valid.")
            return false
        }
        return await run(["simctl", "push", device.udid, app.bundleID, "-"], input: data)
    }

    func openDeviceFolder(_ device: SimDevice) {
        guard let path = device.dataPath else { return }
        NSWorkspace.shared.open(URL(filePath: path))
    }

    // MARK: - Helper

    @discardableResult
    private func run(_ arguments: [String], input: Data? = nil) async -> Bool {
        let result = await Shell.xcrun(arguments, input: input)
        if result.succeeded {
            lastError = nil
        } else {
            lastError = result.error.isEmpty ? String(localized: "Perintah gagal: \(arguments.joined(separator: " "))") : result.error
        }
        return result.succeeded
    }

    // MARK: - Parsing (nonisolated supaya bisa dites dan dipakai dari mana saja)

    nonisolated static func fetchDevices() async -> [SimDevice] {
        async let devicesResult = Shell.xcrun(["simctl", "list", "devices", "-j"])
        async let runtimesResult = Shell.xcrun(["simctl", "list", "runtimes", "-j"])
        return parseDevices(await devicesResult.output, runtimes: await runtimesResult.output)
    }

    private nonisolated struct DeviceList: Decodable {
        struct Device: Decodable {
            let udid: String
            let name: String
            let state: String
            let isAvailable: Bool?
            let dataPath: String?
            let dataPathSize: Int64?
            let lastUsedAt: String?
            let deviceTypeIdentifier: String?
        }
        let devices: [String: [Device]]
    }

    private nonisolated struct RuntimeList: Decodable {
        struct Runtime: Decodable {
            let identifier: String
            let name: String
        }
        let runtimes: [Runtime]
    }

    nonisolated static func parseDevices(_ devicesJSON: Data, runtimes runtimesJSON: Data) -> [SimDevice] {
        guard let list = try? JSONDecoder().decode(DeviceList.self, from: devicesJSON) else { return [] }
        let runtimeNames = (try? JSONDecoder().decode(RuntimeList.self, from: runtimesJSON))
            .map { Dictionary($0.runtimes.map { ($0.identifier, $0.name) }, uniquingKeysWith: { first, _ in first }) }
            ?? [:]
        let dateParser = ISO8601DateFormatter()

        return list.devices.flatMap { runtimeID, devices in
            devices.map { device in
                SimDevice(
                    udid: device.udid,
                    name: device.name,
                    runtimeID: runtimeID,
                    runtimeName: runtimeNames[runtimeID] ?? runtimeName(fromIdentifier: runtimeID),
                    state: device.state,
                    isAvailable: device.isAvailable ?? false,
                    dataPath: device.dataPath,
                    dataSize: device.dataPathSize,
                    lastUsedAt: device.lastUsedAt.flatMap(dateParser.date(from:)),
                    deviceTypeID: device.deviceTypeIdentifier ?? ""
                )
            }
        }
    }

    /// Runtime yang sudah dihapus tidak ada di daftar runtime, jadi namanya
    /// dibentuk dari identifier: "...SimRuntime.iOS-17-2" → "iOS 17.2".
    nonisolated static func runtimeName(fromIdentifier identifier: String) -> String {
        guard let last = identifier.split(separator: ".").last else { return identifier }
        let parts = last.split(separator: "-")
        guard let platform = parts.first else { return String(last) }
        let version = parts.dropFirst().joined(separator: ".")
        return version.isEmpty ? String(platform) : "\(platform) \(version)"
    }

    /// Output `simctl listapps` berformat plist lama (OpenStep), tetap bisa dibaca PropertyListSerialization.
    nonisolated static func parseApps(_ data: Data) -> [SimApp] {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: [String: Any]] else {
            return []
        }
        return plist.compactMap { bundleID, info in
            guard info["ApplicationType"] as? String == "User" else { return nil }
            let name = info["CFBundleDisplayName"] as? String ?? info["CFBundleName"] as? String ?? bundleID
            let container = (info["DataContainer"] as? String).flatMap(URL.init(string:))
            return SimApp(bundleID: bundleID, name: name, dataContainer: container)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}

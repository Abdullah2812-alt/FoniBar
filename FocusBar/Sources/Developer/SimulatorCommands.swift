//
//  SimulatorCommands.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

struct SimCommandError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

extension SimulatorService {
    func perform(_ command: SimCommand) async throws -> String {
        await refresh()
        let booted = devices.filter(\.isBooted)

        if case .boot(let query) = command {
            return try await bootMatching(query)
        }

        guard !booted.isEmpty else {
            throw SimCommandError(message: String(localized: "Tidak ada simulator yang menyala. Coba \"sim boot\"."))
        }
        let names = booted.map(\.name).joined(separator: ", ")

        for device in booted {
            switch command {
            case .appearance(let dark): await setDarkMode(dark, on: device)
            case .statusBar: await applyScreenshotStatusBar(device)
            case .resetStatusBar: await clearStatusBar(device)
            case .screenshot: await screenshot(device)
            case .openURL(let url): await openURL(url, on: device)
            case .shutdown: await shutdown(device)
            case .boot: break
            }
            if let lastError {
                clearError()
                throw SimCommandError(message: lastError)
            }
        }

        return switch command {
        case .appearance(let dark): dark ? String(localized: "Dark mode di \(names)") : String(localized: "Light mode di \(names)")
        case .statusBar: String(localized: "Status bar 9:41 di \(names)")
        case .resetStatusBar: String(localized: "Status bar normal di \(names)")
        case .screenshot: String(localized: "Screenshot \(names) disimpan ke Desktop")
        case .openURL(let url): String(localized: "Membuka \(url) di \(names)")
        case .shutdown: String(localized: "\(names) dimatikan")
        case .boot: ""
        }
    }

    private func bootMatching(_ query: String) async throws -> String {
        guard let device = Self.bestMatch(for: query, in: devices) else {
            throw SimCommandError(message: String(localized: "Tidak ada simulator yang cocok dengan \"\(query)\"."))
        }
        if device.isBooted {
            await showInSimulatorApp(device)
            return String(localized: "\(device.name) sudah menyala")
        }
        await boot(device)
        if let lastError {
            clearError()
            throw SimCommandError(message: lastError)
        }
        return "Menyalakan \(device.name) (\(device.runtimeName))"
    }

    /// Semua kata harus ada di nama ("16 pro" cocok dengan "iPhone 16 Pro"). Kalau beberapa cocok: nama
    /// persis dulu, lalu iOS terbaru, lalu yang terakhir dipakai. Query kosong = terakhir dipakai.
    nonisolated static func bestMatch(for query: String, in devices: [SimDevice]) -> SimDevice? {
        let words = query.lowercased().split(separator: " ").map(String.init)
        let candidates = devices.filter { device in
            device.isAvailable && words.allSatisfy { device.name.lowercased().contains($0) }
        }
        return candidates.max { a, b in
            let aExact = a.name.lowercased() == query.lowercased()
            let bExact = b.name.lowercased() == query.lowercased()
            if aExact != bExact { return bExact }
            if words.isEmpty {
                return (a.lastUsedAt ?? .distantPast) < (b.lastUsedAt ?? .distantPast)
            }
            let order = a.runtimeName.localizedStandardCompare(b.runtimeName)
            if order != .orderedSame { return order == .orderedAscending }
            return (a.lastUsedAt ?? .distantPast) < (b.lastUsedAt ?? .distantPast)
        }
    }
}

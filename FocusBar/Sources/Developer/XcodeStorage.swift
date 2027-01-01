//
//  XcodeStorage.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Observation

nonisolated struct StorageItem: Identifiable, Hashable {
    nonisolated enum Category: String, CaseIterable, Identifiable {
        case derivedData, simulators, deviceSupport, archives, caches

        var id: Self { self }

        var title: String {
            switch self {
            case .derivedData: "DerivedData"
            case .simulators: "Simulator"
            case .deviceSupport: "iOS DeviceSupport"
            case .archives: "Archives"
            case .caches: "Cache"
            }
        }

        var symbol: String {
            switch self {
            case .derivedData: "hammer"
            case .simulators: "iphone"
            case .deviceSupport: "cable.connector"
            case .archives: "archivebox"
            case .caches: "internaldrive"
            }
        }

        var note: String {
            switch self {
            case .derivedData:
                String(localized: "Hasil build dan index. Aman dihapus; Xcode membuatnya ulang saat build berikutnya (build pertama jadi lebih lama).")
            case .simulators:
                String(localized: "Disarankan: simulator yang runtime iOS-nya sudah dihapus, jadi tidak bisa dijalankan lagi. Simulator dihapus permanen lewat simctl.")
            case .deviceSupport:
                String(localized: "Simbol debug per versi iOS dari iPhone yang pernah disambungkan. Dibuat ulang otomatis saat perangkat itu tersambung lagi.")
            case .archives:
                String(localized: "Berisi dSYM untuk membaca crash report. Hapus hanya versi yang sudah tidak beredar di App Store.")
            case .caches:
                String(localized: "Cache SwiftUI Previews dan simulator. Aman dihapus.")
            }
        }
    }

    let category: Category
    let url: URL
    let name: String
    let detail: String
    let lastUsed: Date?
    var size: Int64?
    /// Label peringatan singkat, misalnya "Project sudah tidak ada".
    var flag: String?
    var isSuggested: Bool
    /// Untuk simulator: dihapus lewat `simctl delete`, bukan Trash.
    var simulatorUDID: String?

    var id: String { url.path }
}

@Observable
final class XcodeStorage {
    private(set) var items: [StorageItem] = []
    private(set) var isScanning = false
    private(set) var lastScan: Date?

    func items(in category: StorageItem.Category) -> [StorageItem] {
        items.filter { $0.category == category }
    }

    func totalSize(of items: [StorageItem]) -> Int64 {
        items.reduce(0) { $0 + ($1.size ?? 0) }
    }

    var suggestedIDs: Set<String> {
        Set(items.filter(\.isSuggested).map(\.id))
    }

    func scan() async {
        guard !isScanning else { return }
        isScanning = true
        defer {
            isScanning = false
            lastScan = .now
        }

        async let files = Task.detached(priority: .userInitiated) { Self.discoverFolders() }.value
        async let devices = SimulatorService.fetchDevices()
        let simulatorItems = await devices.map(Self.item(for:))
        items = (await files) + simulatorItems

        // Ukuran simulator sudah dari simctl; sisanya dihitung paralel.
        let pending = items.filter { $0.size == nil }.map(\.url)
        await withTaskGroup(of: (URL, Int64).self) { group in
            for url in pending {
                group.addTask { (url, DirectorySize.of(url)) }
            }
            for await (url, size) in group {
                if let index = items.firstIndex(where: { $0.url == url }) {
                    items[index].size = size
                }
            }
        }
        items.removeAll { $0.category == .caches && $0.size == 0 }
    }

    /// Memindahkan item ke Trash; simulator dihapus lewat simctl.
    /// Mengembalikan total byte yang dibersihkan dan daftar yang gagal.
    func remove(_ ids: Set<String>) async -> (freed: Int64, failures: [String]) {
        var freed: Int64 = 0
        var failures: [String] = []
        for item in items where ids.contains(item.id) {
            if let udid = item.simulatorUDID {
                let result = await Shell.xcrun(["simctl", "delete", udid])
                guard result.succeeded else {
                    failures.append("\(item.name): \(result.error)")
                    continue
                }
            } else {
                do {
                    try FileManager.default.trashItem(at: item.url, resultingItemURL: nil)
                } catch {
                    failures.append("\(item.name): \(error.localizedDescription)")
                    continue
                }
            }
            freed += item.size ?? 0
            items.removeAll { $0.id == item.id }
        }
        return (freed, failures)
    }

    // MARK: - Penemuan folder

    private nonisolated static let developer = URL.homeDirectory.appending(path: "Library/Developer")

    private nonisolated static func discoverFolders() -> [StorageItem] {
        derivedData() + deviceSupport() + archives() + caches()
    }

    private nonisolated static func children(of url: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
    }

    private nonisolated static func modified(_ url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    private nonisolated static func daysAgo(_ date: Date?) -> Double {
        guard let date else { return .infinity }
        return Date.now.timeIntervalSince(date) / 86_400
    }

    private nonisolated static func derivedData() -> [StorageItem] {
        let root = developer.appending(path: "Xcode/DerivedData")
        return children(of: root).map { folder in
            let info = NSDictionary(contentsOf: folder.appending(path: "info.plist"))
            let workspace = info?["WorkspacePath"] as? String
            let lastUsed = info?["LastAccessedDate"] as? Date ?? modified(folder)

            guard let workspace else {
                // Folder bersama seperti ModuleCache.noindex / CompilationCache.noindex.
                let name = folder.lastPathComponent.replacingOccurrences(of: ".noindex", with: "")
                return StorageItem(category: .derivedData, url: folder, name: name,
                                   detail: String(localized: "Cache bersama semua project"), lastUsed: lastUsed,
                                   isSuggested: daysAgo(lastUsed) > 30)
            }

            let missing = !FileManager.default.fileExists(atPath: workspace)
            let name = URL(filePath: workspace).deletingPathExtension().lastPathComponent
            return StorageItem(
                category: .derivedData,
                url: folder,
                name: name,
                detail: (workspace as NSString).abbreviatingWithTildeInPath,
                lastUsed: lastUsed,
                flag: missing ? String(localized: "Project sudah tidak ada") : nil,
                isSuggested: missing || daysAgo(lastUsed) > 30
            )
        }
    }

    private nonisolated static func deviceSupport() -> [StorageItem] {
        let root = developer.appending(path: "Xcode/iOS DeviceSupport")
        return children(of: root).map { folder in
            let lastUsed = modified(folder)
            return StorageItem(
                category: .deviceSupport,
                url: folder,
                name: folder.lastPathComponent,
                detail: String(localized: "Simbol debug perangkat"),
                lastUsed: lastUsed,
                isSuggested: daysAgo(lastUsed) > 90
            )
        }
    }

    private nonisolated static func archives() -> [StorageItem] {
        let root = developer.appending(path: "Xcode/Archives")
        return children(of: root)
            .flatMap { children(of: $0) }
            .filter { $0.pathExtension == "xcarchive" }
            .map { archive in
                let info = NSDictionary(contentsOf: archive.appending(path: "Info.plist"))
                let name = info?["Name"] as? String ?? archive.deletingPathExtension().lastPathComponent
                let created = info?["CreationDate"] as? Date ?? modified(archive)
                let properties = info?["ApplicationProperties"] as? [String: Any]
                let version = properties?["CFBundleShortVersionString"] as? String
                let build = properties?["CFBundleVersion"] as? String
                let versionText = [version.map { "v\($0)" }, build.map { "(\($0))" }]
                    .compactMap { $0 }
                    .joined(separator: " ")
                return StorageItem(
                    category: .archives,
                    url: archive,
                    name: name,
                    detail: versionText.isEmpty ? "Archive" : versionText,
                    lastUsed: created,
                    isSuggested: false
                )
            }
    }

    private nonisolated static func caches() -> [StorageItem] {
        let candidates: [(String, String, String)] = [
            ("Xcode/UserData/Previews", "SwiftUI Previews", "Simulator khusus Previews"),
            ("CoreSimulator/Caches", "Cache simulator", "dyld cache runtime"),
        ]
        return candidates.compactMap { path, name, detail in
            let url = developer.appending(path: path)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return StorageItem(category: .caches, url: url, name: name, detail: detail,
                               lastUsed: modified(url), isSuggested: true)
        }
    }

    private static func item(for device: SimDevice) -> StorageItem {
        StorageItem(
            category: .simulators,
            url: developer.appending(path: "CoreSimulator/Devices/\(device.udid)"),
            name: device.name,
            detail: device.runtimeName,
            lastUsed: device.lastUsedAt,
            size: device.dataSize,
            flag: device.isAvailable ? nil : String(localized: "Runtime tidak tersedia"),
            isSuggested: !device.isAvailable,
            simulatorUDID: device.udid
        )
    }
}

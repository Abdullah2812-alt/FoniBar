//
//  BuildWatcher.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation
import SwiftData

/// Memantau manifest log build di semua folder DerivedData. Polling ringan:
/// tiap beberapa detik hanya membaca tanggal ubah file; isinya dibaca kalau berubah.
@Observable
final class BuildWatcher {
    private(set) var lastBuild: BuildEvent?
    var onBuildFinished: ((BuildEvent) -> Void)?

    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private var knownIDs: Set<String> = []
    @ObservationIgnored private var modificationDates: [URL: Date] = [:]
    @ObservationIgnored private var task: Task<Void, Never>?

    private nonisolated static let derivedData = URL.homeDirectory.appending(path: "Library/Developer/Xcode/DerivedData")
    /// Build yang selesai lebih lama dari ini saat ditemukan tidak lagi diberitahukan.
    private static let freshness: TimeInterval = 90

    init(container: ModelContainer) {
        self.container = container
    }

    func start() {
        guard task == nil else { return }
        let descriptor = FetchDescriptor<BuildRecord>()
        knownIDs = Set(((try? container.mainContext.fetch(descriptor)) ?? []).map(\.logID))

        task = Task { [weak self] in
            // Pemindaian pertama hanya mengimpor riwayat lama, tanpa pemberitahuan.
            await self?.poll(notify: false)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3), tolerance: .seconds(1))
                await self?.poll(notify: true)
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func poll(notify: Bool) async {
        let previous = modificationDates
        let (dates, events) = await Task.detached(priority: .utility) {
            Self.scan(previousDates: previous)
        }.value
        modificationDates = dates

        let fresh = events.filter { !knownIDs.contains($0.id) }
        guard !fresh.isEmpty else { return }

        let context = container.mainContext
        for event in fresh {
            context.insert(BuildRecord(event))
            knownIDs.insert(event.id)
        }
        try? context.save()

        guard let latest = fresh.max(by: { $0.end < $1.end }) else { return }
        lastBuild = latest
        if notify, Date.now.timeIntervalSince(latest.end) < Self.freshness {
            onBuildFinished?(latest)
        }
    }

    /// Mengembalikan tanggal ubah semua manifest, dan event dari manifest yang berubah.
    private nonisolated static func scan(previousDates: [URL: Date]) -> ([URL: Date], [BuildEvent]) {
        let folders = (try? FileManager.default.contentsOfDirectory(
            at: derivedData, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        )) ?? []

        var dates: [URL: Date] = [:]
        var events: [BuildEvent] = []
        for folder in folders {
            let manifest = folder.appending(path: "Logs/Build/LogStoreManifest.plist")
            guard let modified = try? manifest.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate else {
                continue
            }
            dates[manifest] = modified
            guard previousDates[manifest] != modified, let data = try? Data(contentsOf: manifest) else { continue }

            // Nama folder: "<Project>-<hash acak>".
            let fallback = folder.lastPathComponent.split(separator: "-").dropLast().joined(separator: "-")
            events += BuildLogParser.parse(manifest: data, fallbackProject: fallback)
        }
        return (dates, events)
    }
}

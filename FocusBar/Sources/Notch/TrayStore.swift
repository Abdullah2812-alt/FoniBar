//
//  TrayStore.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation

/// Tempat parkir file di notch. File tidak disalin; yang disimpan *bookmark*, yang tetap
/// valid walau file dipindah atau di-rename.
@Observable
final class TrayStore {
    struct Item: Identifiable, Hashable {
        let id = UUID()
        let url: URL
    }

    private(set) var items: [Item] = []
    @ObservationIgnored private let defaultsKey = "trayBookmarks"

    init() {
        load()
    }

    func add(_ urls: [URL]) {
        let existing = Set(items.map(\.url.standardizedFileURL))
        let new = urls
            .filter(\.isFileURL)
            .filter { !existing.contains($0.standardizedFileURL) }
            .map { Item(url: $0) }
        guard !new.isEmpty else { return }
        items.append(contentsOf: new)
        save()
    }

    func remove(_ item: Item) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clear() {
        items.removeAll()
        save()
    }

    private func save() {
        let bookmarks = items.compactMap { try? $0.url.bookmarkData() }
        UserDefaults.standard.set(bookmarks, forKey: defaultsKey)
    }

    private func load() {
        guard let bookmarks = UserDefaults.standard.array(forKey: defaultsKey) as? [Data] else { return }
        items = bookmarks.compactMap { data in
            var isStale = false
            guard let url = try? URL(resolvingBookmarkData: data, bookmarkDataIsStale: &isStale),
                  FileManager.default.fileExists(atPath: url.path) else { return nil }
            return Item(url: url)
        }
    }
}

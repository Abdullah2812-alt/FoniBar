//
//  UpdateChecker.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Observation

/// Nomor versi "1.2.3" (awalan "v" boleh); bagian yang kurang dianggap 0.
nonisolated struct AppVersion: Comparable, CustomStringConvertible {
    let parts: [Int]

    init?(_ text: String) {
        var trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.first == "v" || trimmed.first == "V" { trimmed.removeFirst() }
        // Akhiran seperti "-beta" diabaikan.
        let core = trimmed.split(separator: "-", maxSplits: 1).first.map(String.init) ?? ""
        let numbers = core.split(separator: ".").map { Int($0) }
        guard !numbers.isEmpty, numbers.allSatisfy({ $0 != nil }) else { return nil }
        parts = numbers.compactMap { $0 }
    }

    var description: String { parts.map(String.init).joined(separator: ".") }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        let count = max(lhs.parts.count, rhs.parts.count)
        for index in 0..<count {
            let left = index < lhs.parts.count ? lhs.parts[index] : 0
            let right = index < rhs.parts.count ? rhs.parts[index] : 0
            if left != right { return left < right }
        }
        return false
    }

    static func == (lhs: AppVersion, rhs: AppVersion) -> Bool { !(lhs < rhs) && !(rhs < lhs) }
}

/// Rilis terbaru di GitHub.
nonisolated struct ReleaseInfo: Equatable {
    let version: String
    let page: URL
    let download: URL?
    let notes: String

    /// Membaca jawaban `GET /repos/{owner}/{repo}/releases/latest`.
    static func parse(_ data: Data) throws -> ReleaseInfo {
        struct Asset: Decodable { let name: String; let browser_download_url: URL }
        struct Release: Decodable {
            let tag_name: String
            let html_url: URL
            let body: String?
            let draft: Bool?
            let prerelease: Bool?
            let assets: [Asset]?
        }
        let release = try JSONDecoder().decode(Release.self, from: data)
        guard release.draft != true, release.prerelease != true,
              let version = AppVersion(release.tag_name) else {
            throw CocoaError(.coderInvalidValue)
        }
        let dmg = release.assets?.first { $0.name.lowercased().hasSuffix(".dmg") }
        return ReleaseInfo(version: version.description, page: release.html_url,
                           download: dmg?.browser_download_url, notes: release.body ?? "")
    }

    /// Ditawarkan hanya kalau lebih baru dari versi terpasang dan belum dilewati pengguna.
    func shouldOffer(installed: String, skipped: String?) -> Bool {
        guard let latest = AppVersion(version), let current = AppVersion(installed), current < latest else { return false }
        if let skipped, let skippedVersion = AppVersion(skipped), latest <= skippedVersion { return false }
        return true
    }
}

/// Mengecek rilis terbaru di GitHub saat app dibuka dan sehari sekali.
/// Hanya satu permintaan ke api.github.com; tidak ada data pengguna yang dikirim.
@Observable
final class UpdateChecker {
    enum Status: Equatable {
        case idle
        case checking
        case upToDate
        case available(ReleaseInfo)
        case failed
    }

    static let endpoint = URL(string: "https://api.github.com/repos/Abdullah2812-alt/FoniBar/releases/latest")!

    private(set) var status: Status = .idle
    private(set) var lastChecked: Date?
    /// Dipanggil sekali per versi baru yang ditemukan pengecekan otomatis.
    @ObservationIgnored var onAvailable: ((ReleaseInfo) -> Void)?
    @ObservationIgnored private var announced: String?
    @ObservationIgnored private var loop: Task<Void, Never>?

    static var installedVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            // Tunggu sebentar supaya tidak ikut membebani saat app baru dibuka.
            try? await Task.sleep(for: .seconds(20))
            while !Task.isCancelled {
                if Preferences.checkForUpdates { await self?.check(manual: false) }
                try? await Task.sleep(for: .seconds(24 * 3600))
            }
        }
    }

    func check(manual: Bool) async {
        guard status != .checking else { return }
        status = .checking
        do {
            var request = URLRequest(url: Self.endpoint, timeoutInterval: 15)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("Fonibar/\(Self.installedVersion)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let release = try ReleaseInfo.parse(data)
            lastChecked = .now
            // Pengecekan manual tetap menampilkan versi yang pernah dilewati.
            let skipped = manual ? nil : Preferences.skippedUpdateVersion
            if release.shouldOffer(installed: Self.installedVersion, skipped: skipped) {
                status = .available(release)
                if !manual, announced != release.version {
                    announced = release.version
                    onAvailable?(release)
                }
            } else {
                status = .upToDate
            }
        } catch {
            status = .failed
        }
    }

    func download(_ release: ReleaseInfo) {
        NSWorkspace.shared.open(release.download ?? release.page)
    }

    func skip(_ release: ReleaseInfo) {
        Preferences.skippedUpdateVersion = release.version
        status = .upToDate
    }
}

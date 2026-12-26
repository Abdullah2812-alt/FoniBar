//
//  ProvisioningProfiles.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation
import Security

/// Isi satu file .mobileprovision / .provisionprofile.
nonisolated struct ProvisioningProfile: Identifiable, Equatable, Sendable {
    enum Kind: String, Sendable, CaseIterable {
        case development = "Development"
        case adHoc = "Ad Hoc"
        case appStore = "App Store"
        case enterprise = "Enterprise"
    }

    enum Status: Equatable, Sendable {
        case valid, expiringSoon, expired
    }

    let url: URL
    let uuid: String
    let name: String
    let appIDName: String
    let teamName: String
    let teamID: String
    /// "TEAMID.com.contoh.app" tanpa prefix tim: "com.contoh.app" (bisa "*").
    let bundleID: String
    let platforms: [String]
    let kind: Kind
    let deviceCount: Int
    let created: Date
    let expires: Date
    let isXcodeManaged: Bool
    let certificateCount: Int
    /// Nama entitlement yang menarik (push, app groups, iCloud, dsb.), sudah diurutkan.
    let entitlements: [String]
    let apsEnvironment: String?

    var id: String { url.path }

    func status(now: Date = .now) -> Status {
        if expires <= now { return .expired }
        return expires.timeIntervalSince(now) < 30 * 86_400 ? .expiringSoon : .valid
    }

    func daysLeft(now: Date = .now) -> Int {
        Int((expires.timeIntervalSince(now) / 86_400).rounded(.down))
    }
}

nonisolated enum ProfileParser {
    /// Lokasi profil: Xcode 16+ di UserData, versi lama di MobileDevice.
    static func folders(home: URL) -> [URL] {
        [home.appending(path: "Library/Developer/Xcode/UserData/Provisioning Profiles"),
         home.appending(path: "Library/MobileDevice/Provisioning Profiles")]
    }

    /// File profil adalah plist yang dibungkus tanda tangan CMS (PKCS#7).
    static func decodeCMS(_ data: Data) -> Data? {
        var decoder: CMSDecoder?
        guard CMSDecoderCreate(&decoder) == errSecSuccess, let decoder else { return nil }
        let status = data.withUnsafeBytes { buffer in
            CMSDecoderUpdateMessage(decoder, buffer.baseAddress!, buffer.count)
        }
        guard status == errSecSuccess, CMSDecoderFinalizeMessage(decoder) == errSecSuccess else { return nil }
        var content: CFData?
        guard CMSDecoderCopyContent(decoder, &content) == errSecSuccess, let content else { return nil }
        return content as Data
    }

    static func profile(fromPlist data: Data, url: URL) -> ProvisioningProfile? {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let uuid = plist["UUID"] as? String,
              let expires = plist["ExpirationDate"] as? Date else { return nil }

        let entitlements = plist["Entitlements"] as? [String: Any] ?? [:]
        let teamID = (plist["TeamIdentifier"] as? [String])?.first ?? ""
        let appID = entitlements["application-identifier"] as? String
            ?? entitlements["com.apple.application-identifier"] as? String ?? ""
        let devices = (plist["ProvisionedDevices"] as? [String])?.count
        let getTaskAllow = entitlements["get-task-allow"] as? Bool
            ?? entitlements["com.apple.developer.get-task-allow"] as? Bool ?? false

        return ProvisioningProfile(
            url: url,
            uuid: uuid,
            name: plist["Name"] as? String ?? uuid,
            appIDName: plist["AppIDName"] as? String ?? "",
            teamName: plist["TeamName"] as? String ?? "",
            teamID: teamID,
            bundleID: bundleID(fromApplicationIdentifier: appID, teamID: teamID),
            platforms: plist["Platform"] as? [String] ?? [],
            kind: kind(provisionsAllDevices: plist["ProvisionsAllDevices"] as? Bool ?? false,
                       deviceCount: devices, getTaskAllow: getTaskAllow),
            deviceCount: devices ?? 0,
            created: plist["CreationDate"] as? Date ?? expires,
            expires: expires,
            isXcodeManaged: plist["IsXcodeManaged"] as? Bool ?? false,
            certificateCount: (plist["DeveloperCertificates"] as? [Data])?.count ?? 0,
            entitlements: interestingEntitlements(entitlements),
            apsEnvironment: entitlements["aps-environment"] as? String
                ?? entitlements["com.apple.developer.aps-environment"] as? String
        )
    }

    static func bundleID(fromApplicationIdentifier appID: String, teamID: String) -> String {
        guard let dot = appID.firstIndex(of: ".") else { return appID }
        let prefix = appID[..<dot]
        // Prefix biasanya Team ID, tapi App ID lama bisa memakai prefix lain (10 karakter).
        return prefix == teamID || prefix.count == 10 ? String(appID[appID.index(after: dot)...]) : appID
    }

    static func kind(provisionsAllDevices: Bool, deviceCount: Int?, getTaskAllow: Bool) -> ProvisioningProfile.Kind {
        if provisionsAllDevices { return .enterprise }
        guard deviceCount != nil else { return .appStore }
        return getTaskAllow ? .development : .adHoc
    }

    /// Entitlement bawaan semua profil tidak informatif; tampilkan yang menandakan kemampuan app.
    static func interestingEntitlements(_ entitlements: [String: Any]) -> [String] {
        let boring: Set = ["application-identifier", "com.apple.application-identifier",
                           "com.apple.developer.team-identifier", "get-task-allow",
                           "com.apple.developer.get-task-allow", "keychain-access-groups"]
        return entitlements.keys.filter { !boring.contains($0) }.sorted()
    }

    /// Profil lama yang sudah digantikan profil lebih baru dengan nama, tim, dan bundle ID sama.
    static func superseded(_ profiles: [ProvisioningProfile]) -> Set<String> {
        var result = Set<String>()
        let groups = Dictionary(grouping: profiles) { "\($0.teamID)|\($0.bundleID)|\($0.name)|\($0.kind.rawValue)" }
        for group in groups.values where group.count > 1 {
            let newest = group.max { ($0.created, $0.expires) < ($1.created, $1.expires) }
            for profile in group where profile.id != newest?.id { result.insert(profile.id) }
        }
        return result
    }

    static func load(from folders: [URL]) -> [ProvisioningProfile] {
        folders.flatMap { folder -> [ProvisioningProfile] in
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            return files
                .filter { ["mobileprovision", "provisionprofile"].contains($0.pathExtension) }
                .compactMap { url in
                    guard let data = try? Data(contentsOf: url), let plist = decodeCMS(data) else { return nil }
                    return profile(fromPlist: plist, url: url)
                }
        }
        .sorted { $0.expires > $1.expires }
    }
}

@Observable
final class ProfileLibrary {
    private(set) var profiles: [ProvisioningProfile] = []
    private(set) var superseded: Set<String> = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false

    func expired(now: Date = .now) -> [ProvisioningProfile] {
        profiles.filter { $0.status(now: now) == .expired }
    }

    /// Kedaluwarsa atau sudah digantikan versi baru: aman dibuang.
    func removable(now: Date = .now) -> [ProvisioningProfile] {
        profiles.filter { $0.status(now: now) == .expired || superseded.contains($0.id) }
    }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let folders = ProfileParser.folders(home: FileManager.default.homeDirectoryForCurrentUser)
        let loaded = await Task.detached(priority: .userInitiated) { ProfileParser.load(from: folders) }.value
        profiles = loaded
        superseded = ProfileParser.superseded(loaded)
        hasLoaded = true
    }

    /// Ke Tempat Sampah, bukan dihapus permanen: bisa dikembalikan dari Finder.
    @discardableResult
    func moveToTrash(_ items: [ProvisioningProfile]) async -> Int {
        var moved = 0
        for profile in items where (try? FileManager.default.trashItem(at: profile.url, resultingItemURL: nil)) != nil {
            moved += 1
        }
        await load()
        return moved
    }
}

//
//  ProfileTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Provisioning profile")
struct ProfileTests {
    static let now = Date(timeIntervalSince1970: 1_800_000_000)

    static func plist(name: String = "Dev App", devices: [String]? = ["a", "b"], getTaskAllow: Bool = true,
                      allDevices: Bool = false, created: Date = now, expires: Date = now.addingTimeInterval(90 * 86_400)) -> Data {
        var dict: [String: Any] = [
            "UUID": UUID().uuidString, "Name": name, "AppIDName": "Contoh", "TeamName": "Tim Saya",
            "TeamIdentifier": ["ABCDE12345"], "Platform": ["iOS"], "CreationDate": created, "ExpirationDate": expires,
            "IsXcodeManaged": true, "DeveloperCertificates": [Data([1]), Data([2])],
            "Entitlements": ["application-identifier": "ABCDE12345.com.contoh.app", "get-task-allow": getTaskAllow,
                             "aps-environment": "development", "com.apple.security.application-groups": ["group.x"],
                             "keychain-access-groups": ["ABCDE12345.*"]] as [String: Any],
        ]
        if let devices { dict["ProvisionedDevices"] = devices }
        if allDevices { dict["ProvisionsAllDevices"] = true }
        return try! PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
    }

    static func make(_ data: Data, file: String = UUID().uuidString) -> ProvisioningProfile {
        ProfileParser.profile(fromPlist: data, url: URL(filePath: "/tmp/\(file).mobileprovision"))!
    }

    @Test("Isi profil dibaca lengkap")
    func parse() {
        let profile = Self.make(Self.plist())
        #expect(profile.bundleID == "com.contoh.app")
        #expect(profile.teamID == "ABCDE12345")
        #expect(profile.kind == .development)
        #expect(profile.deviceCount == 2)
        #expect(profile.certificateCount == 2)
        #expect(profile.apsEnvironment == "development")
        // Entitlement bawaan disembunyikan.
        #expect(profile.entitlements == ["aps-environment", "com.apple.security.application-groups"])
    }

    @Test("Jenis profil dari perangkat dan get-task-allow")
    func kinds() {
        #expect(Self.make(Self.plist(getTaskAllow: false)).kind == .adHoc)
        #expect(Self.make(Self.plist(devices: nil, getTaskAllow: false)).kind == .appStore)
        #expect(Self.make(Self.plist(devices: nil, allDevices: true)).kind == .enterprise)
    }

    @Test("Bundle ID tanpa prefix tim, wildcard tetap")
    func bundleIDs() {
        #expect(ProfileParser.bundleID(fromApplicationIdentifier: "ABCDE12345.*", teamID: "ABCDE12345") == "*")
        #expect(ProfileParser.bundleID(fromApplicationIdentifier: "ABCDE12345.id.co.app", teamID: "XYZ") == "id.co.app")
        #expect(ProfileParser.bundleID(fromApplicationIdentifier: "com.tanpa.prefix", teamID: "ABCDE12345") == "com.tanpa.prefix")
    }

    @Test("Status: aktif, segera habis, kedaluwarsa")
    func status() {
        let now = Self.now
        #expect(Self.make(Self.plist()).status(now: now) == .valid)
        let soon = Self.make(Self.plist(expires: now.addingTimeInterval(10 * 86_400)))
        #expect(soon.status(now: now) == .expiringSoon)
        #expect(soon.expiryText(now: now) == "10 hari lagi")
        let old = Self.make(Self.plist(expires: now.addingTimeInterval(-5 * 86_400)))
        #expect(old.status(now: now) == .expired)
        #expect(old.expiryText(now: now) == "Habis 5 hari lalu")
    }

    @Test("Versi lama dengan nama dan bundle sama ditandai; yang terbaru tidak")
    func superseded() {
        let now = Self.now
        let older = Self.make(Self.plist(created: now.addingTimeInterval(-100 * 86_400)))
        let newer = Self.make(Self.plist(created: now))
        let other = Self.make(Self.plist(name: "Lain"))
        let result = ProfileParser.superseded([older, newer, other])
        #expect(result == [older.id])
    }

    @Test("Data yang bukan CMS ditolak tanpa crash")
    func invalidCMS() {
        #expect(ProfileParser.decodeCMS(Data("bukan profil".utf8)) == nil)
    }
}

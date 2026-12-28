//
//  UpdateCheckerTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite struct UpdateCheckerTests {
    private func json(tag: String, draft: Bool = false, prerelease: Bool = false, assets: [String] = ["Fonibar-0.1.2.dmg"]) -> Data {
        let list = assets.map { #"{"name": "\#($0)", "browser_download_url": "https://github.com/x/y/releases/download/v1/\#($0)"}"# }
        return Data("""
        {"tag_name": "\(tag)", "html_url": "https://github.com/x/y/releases/tag/\(tag)",
         "body": "## Perbaikan\\n\\n- **Notch** kini selalu terbuka.", "draft": \(draft), "prerelease": \(prerelease),
         "assets": [\(list.joined(separator: ","))]}
        """.utf8)
    }

    @Test("Perbandingan versi: angka, bukan teks")
    func compare() throws {
        let v = { (text: String) in try #require(AppVersion(text)) }
        #expect(try v("0.1.10") > v("0.1.9"))
        #expect(try v("v0.2.0") > v("0.1.99"))
        #expect(try v("1.0") == v("1.0.0"))
        #expect(try v("1.0.0-beta") == v("1.0.0"))
        #expect(AppVersion("abc") == nil)
        #expect(AppVersion("") == nil)
    }

    @Test("Membaca rilis GitHub dan memilih file DMG")
    func parse() throws {
        let release = try ReleaseInfo.parse(json(tag: "v0.1.2", assets: ["notes.txt", "Fonibar-0.1.2.dmg"]))
        #expect(release.version == "0.1.2")
        #expect(release.download?.lastPathComponent == "Fonibar-0.1.2.dmg")
        #expect(release.page.absoluteString.hasSuffix("/v0.1.2"))

        let noDMG = try ReleaseInfo.parse(json(tag: "v0.1.2", assets: []))
        #expect(noDMG.download == nil)
    }

    @Test("Draft, prerelease, dan tag aneh tidak ditawarkan")
    func rejectsNonReleases() {
        #expect(throws: (any Error).self) { try ReleaseInfo.parse(json(tag: "v0.2.0", draft: true)) }
        #expect(throws: (any Error).self) { try ReleaseInfo.parse(json(tag: "v0.2.0", prerelease: true)) }
        #expect(throws: (any Error).self) { try ReleaseInfo.parse(json(tag: "nightly")) }
        #expect(throws: (any Error).self) { try ReleaseInfo.parse(Data("{}".utf8)) }
    }

    @Test("Ditawarkan hanya kalau lebih baru dan belum dilewati")
    func offer() throws {
        let release = try ReleaseInfo.parse(json(tag: "v0.1.2"))
        #expect(release.shouldOffer(installed: "0.1.1", skipped: nil))
        #expect(!release.shouldOffer(installed: "0.1.2", skipped: nil))
        #expect(!release.shouldOffer(installed: "0.2.0", skipped: nil))
        #expect(!release.shouldOffer(installed: "0.1.1", skipped: "0.1.2"))
        #expect(release.shouldOffer(installed: "0.1.0", skipped: "0.1.1"))
    }
}

//
//  ParsingTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import Testing
@testable import FocusBar

@Suite("Perintah Quick Capture")
struct CommandTests {
    @Test("Teks biasa jadi tugas", arguments: ["beli kopi", "Review PR #12", "fokus pada desain"])
    func plainTextIsTask(text: String) {
        #expect(Command(text) == .task(text))
    }

    @Test("Perintah fokus dengan dan tanpa durasi")
    func focusCommands() {
        #expect(Command("fokus") == .focus(minutes: nil))
        #expect(Command("fokus 25") == .focus(minutes: 25))
        #expect(Command("Focus 50") == .focus(minutes: 50))
        #expect(Command("  fokus 10  ") == .focus(minutes: 10))
    }

    @Test("Durasi dibatasi 1–180 menit")
    func clampsMinutes() {
        #expect(Command("fokus 500") == .focus(minutes: 180))
        #expect(Command("fokus 0") == .focus(minutes: 1))
    }

    @Test("'fokus' diikuti kata lain tetap jadi tugas")
    func focusFollowedByWord() {
        #expect(Command("fokus besok") == .task("fokus besok"))
    }

    @Test("Teks kosong atau spasi saja")
    func empty() {
        #expect(Command("") == .empty)
        #expect(Command("   ") == .empty)
    }
}

@Suite("Pencocokan situs")
struct SiteMatcherTests {
    @Test("Normalisasi input domain", arguments: [
        ("https://www.YouTube.com/watch?v=1", "youtube.com"),
        ("youtube.com", "youtube.com"),
        (" x.com/home ", "x.com"),
        ("reddit.com:443/r/swift", "reddit.com"),
        ("http://m.facebook.com#top", "m.facebook.com"),
    ])
    func normalize(input: String, expected: String) {
        #expect(SiteMatcher.normalize(input) == expected)
    }

    @Test("Input yang bukan domain ditolak", arguments: ["localhost", "bukan domain", "", ".com", "youtube."])
    func rejectsInvalid(input: String) {
        #expect(SiteMatcher.normalize(input) == nil)
    }

    @Test("Subdomain cocok, domain mirip tidak")
    func match() {
        let list = ["youtube.com", "x.com"]
        #expect(SiteMatcher.match(host: "m.youtube.com", in: list) == "youtube.com")
        #expect(SiteMatcher.match(host: "YouTube.com", in: list) == "youtube.com")
        #expect(SiteMatcher.match(host: "notyoutube.com", in: list) == nil)
        #expect(SiteMatcher.match(host: "box.com", in: list) == nil)
    }
}

@Suite("Hotkey dan format durasi")
struct FormattingTests {
    @Test("Tampilan hotkey default")
    func defaultHotKey() {
        #expect(HotKeyCombo.default.display == "⌃⌥Space")
    }

    @Test("Durasi singkat", arguments: [
        (30.0, "<1m"),
        (60.0, "1m"),
        (2_700.0, "45m"),
        (3_600.0, "1j 0m"),
        (5_400.0, "1j 30m"),
    ])
    func shortDuration(seconds: Double, expected: String) {
        #expect(seconds.shortDuration == expected)
    }
}

@Suite struct EnglishCommandAliasTests {
    @Test("Perintah versi Inggris di petunjuk juga bisa dijalankan",
          arguments: ["open build", "open doctor", "open storage", "open profiles", "open summary",
                      "open simulators", "open stats", "open tasks", "focus 25"])
    func aliases(_ text: String) {
        let command = Command(text)
        #expect(command != .task(text))
        #expect(command != .empty)
    }
}

@Suite struct GitPollingTests {
    @Test("Cek git jarang saat notch tertutup")
    func interval() {
        #expect(GitService.interval(visible: true) == .seconds(8))
        #expect(GitService.interval(visible: false) == .seconds(60))
    }
}

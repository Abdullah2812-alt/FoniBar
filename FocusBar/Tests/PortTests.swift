//
//  PortTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Port Manager")
struct PortTests {
    /// Potongan output `lsof -nP -iTCP -sTCP:LISTEN -Fpcn` asli (dengan field tambahan yang diabaikan).
    static let lsof = """
    p644
    crapportd
    f12
    n*:59304
    TST=LISTEN
    f14
    n*:59304
    p699
    cRedis\\x20Insight
    f18
    n127.0.0.1:5530
    p708
    cControlCenter
    f10
    n*:7000
    f11
    n*:7000
    f12
    n*:5000
    p9001
    cnode
    f22
    n[::1]:5173
    f23
    n127.0.0.1:5173
    """

    @Test("lsof: IPv4 + IPv6 digabung, urut per port")
    func parse() throws {
        let ports = PortParser.listening(Self.lsof)
        #expect(ports.map(\.port) == [5000, 5173, 5530, 7000, 59304])
        let vite = try #require(ports.first { $0.port == 5173 })
        #expect(vite.pid == 9001)
        #expect(vite.addresses == ["[::1]", "127.0.0.1"])
        #expect(vite.isLocalOnly)
        let airplay = try #require(ports.first { $0.port == 7000 })
        #expect(airplay.addresses == ["*"])
        #expect(!airplay.isLocalOnly)
        #expect(PortParser.listening("").isEmpty)
    }

    @Test("Alamat dan port dipisah dari titik dua terakhir")
    func address() {
        #expect(PortParser.splitAddress("*:3000")! == ("*", 3000))
        #expect(PortParser.splitAddress("[::1]:5173")! == ("[::1]", 5173))
        #expect(PortParser.splitAddress("[fe80::1%lo0]:8080")! == ("[fe80::1%lo0]", 8080))
        #expect(PortParser.splitAddress("*:*") == nil)
    }

    @Test("ps dan cwd")
    func details() {
        let ps = PortParser.commandLines("  9001 node /Users/me/app/node_modules/.bin/vite --port 5173\n 708 /System/Library/CoreServices/ControlCenter.app/Contents/MacOS/ControlCenter\n")
        #expect(ps[9001] == "node /Users/me/app/node_modules/.bin/vite --port 5173")
        #expect(ps[708]?.hasSuffix("ControlCenter") == true)
        let cwd = PortParser.directories("p9001\nfcwd\nn/Users/me/app\np708\nfcwd\nn/\n")
        #expect(cwd[9001]?.path == "/Users/me/app")
        #expect(cwd[708] == nil)
    }

    @Test("Jenis, nama tool, dan catatan AirPlay")
    func classify() {
        #expect(PortClassifier.kind(command: "node", port: 5173, commandLine: nil) == .devServer)
        #expect(PortClassifier.kind(command: "postgres", port: 5432, commandLine: nil) == .database)
        #expect(PortClassifier.kind(command: "ControlCenter", port: 5000, commandLine: nil) == .system)
        #expect(PortClassifier.kind(command: "Slack", port: 49200, commandLine: "/Applications/Slack.app/x") == .app)
        #expect(PortClassifier.kind(command: "Foo", port: 3000, commandLine: "/usr/local/bin/foo") == .devServer)

        #expect(PortClassifier.displayName(command: "node", commandLine: "node /Users/me/app/node_modules/.bin/vite --port 5173") == "node · vite")
        #expect(PortClassifier.displayName(command: "python3", commandLine: "python3 manage.py runserver") == "python3 · manage.py")
        #expect(PortClassifier.displayName(command: "python3", commandLine: "python3 -m http.server 8000") == "python3 · http.server")
        #expect(PortClassifier.displayName(command: "Redis\\x20Insight", commandLine: nil) == "Redis Insight")
        #expect(PortClassifier.displayName(command: "GitHub\\x20Desktop\\x20Helper\\x20(Renderer", commandLine: nil) == "GitHub Desktop Helper")
        #expect(PortClassifier.kind(command: "Redis\\x20Insight", port: 5530, commandLine: nil) == .app)
        #expect(PortClassifier.kind(command: "redis-server", port: 6379, commandLine: nil) == .database)

        #expect(PortClassifier.note(command: "ControlCenter", port: 5000)?.contains("AirPlay") == true)
        #expect(PortClassifier.note(command: "ControlCenter", port: 59304) == nil)
    }

    @Test("Quick Capture: port")
    func command() {
        #expect(Command("port") == .dashboard(.ports))
        #expect(Command("port 3000") == .port(3000))
        #expect(Command("buka port") == .dashboard(.ports))
        #expect(Command("port 99999") == .task("port 99999"))
        #expect(Command("port baru di server") == .task("port baru di server"))
    }
}

//
//  DoctorTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Environment Doctor")
struct DoctorTests {
    @Test("Variabel dari shell dibaca lewat penanda, teks sambutan diabaikan")
    func shellEnvironment() {
        let output = """
        Welcome back! 🚀
        @@FOCUSBAR@@PATH=/opt/homebrew/bin:/usr/bin
        @@FOCUSBAR@@ANDROID_HOME=
        """
        let env = DoctorParser.shellEnvironment(from: output)
        #expect(env == ["PATH": "/opt/homebrew/bin:/usr/bin"])
    }

    @Test("PATH digabung dengan lokasi umum tanpa duplikat")
    func searchPath() {
        let path = DoctorParser.searchPath(shellPath: "/a:/opt/homebrew/bin::/a", home: "/Users/x")
        #expect(path.first == "/a")
        #expect(path.filter { $0 == "/opt/homebrew/bin" }.count == 1)
        #expect(path.contains("/Users/x/.rbenv/shims"))
    }

    @Test("Versi dari output tool")
    func versions() throws {
        #expect(DoctorParser.version(in: "git version 2.54.0 (Apple Git-157)") == "2.54.0")
        #expect(DoctorParser.version(in: "v22.23.0") == "22.23.0")
        #expect(DoctorParser.swiftVersion("swift-driver version: 1.168.6 Apple Swift version 6.4 (swiftlang-6.4.0.34.1)") == "6.4")
        let xcode = try #require(DoctorParser.xcodeBuild("Xcode 27.0\nBuild version 27A266a"))
        #expect(xcode.version == "27.0")
        #expect(xcode.build == "27A266a")
        let flutter = try #require(DoctorParser.flutter("Downloading...\n{\"frameworkVersion\":\"3.41.7\",\"channel\":\"stable\",\"dartSdkVersion\":\"3.11.5\"}"))
        #expect(flutter.version == "3.41.7")
        #expect(flutter.dart == "3.11.5")
    }

    @Test("Xcode: lisensi, xcode-select, dan banyak instalasi")
    func xcode() {
        let installs = [DoctorParser.XcodeInstall(path: "/Applications/Xcode-27.0.0.app", version: "27.0"),
                        DoctorParser.XcodeInstall(path: "/Applications/Xcode-26.4.app", version: "26.4")]
        let fine = DoctorParser.xcodeCheck(installs: installs, selectedPath: "/Applications/Xcode-27.0.0.app/Contents/Developer",
                                           versionOutput: "Xcode 27.0\nBuild version 27A266a", versionError: "")
        #expect(fine.status == .info)
        #expect(fine.detail.contains("2 instalasi"))

        let license = DoctorParser.xcodeCheck(installs: installs, selectedPath: nil, versionOutput: "",
                                              versionError: "You have not agreed to the Xcode license agreements.")
        #expect(license.status == .problem)
        #expect(license.fix == .command("sudo xcodebuild -license accept"))

        let clt = DoctorParser.xcodeCheck(installs: installs, selectedPath: "/Library/Developer/CommandLineTools",
                                          versionOutput: "", versionError: "")
        #expect(clt.status == .warning)
        #expect(clt.fix == .command("sudo xcode-select -s /Applications/Xcode-27.0.0.app"))

        #expect(DoctorParser.xcodeCheck(installs: [], selectedPath: nil, versionOutput: "", versionError: "").status == .problem)
    }

    @Test("Ruby: sistem, banyak pengelola, dan shims ganda")
    func ruby() {
        let mixed = DoctorParser.rubyCheck(paths: ["/opt/homebrew/opt/ruby/bin/ruby", "/Users/x/.rbenv/shims/ruby",
                                                   "/Users/x/.rbenv/shims/ruby", "/usr/bin/ruby"], activeVersion: "3.4.7")
        #expect(mixed.status == .warning)
        #expect(mixed.problem?.contains("2 pengelola") == true)
        #expect(mixed.detail == "3.4.7 · Homebrew")

        let system = DoctorParser.rubyCheck(paths: ["/usr/bin/ruby"], activeVersion: "2.6.10")
        #expect(system.status == .warning)

        let single = DoctorParser.rubyCheck(paths: ["/Users/x/.rbenv/shims/ruby", "/usr/bin/ruby"], activeVersion: "3.3.0")
        #expect(single.status == .ok)
    }

    @Test("Android: tanpa SDK cukup info, tanpa cmdline-tools peringatan")
    func android() {
        #expect(DoctorParser.androidCheck(root: "/sdk") { _ in false }.status == .info)
        let partial = DoctorParser.androidCheck(root: "/sdk") { $0 == "/sdk" || $0.hasSuffix("adb") }
        #expect(partial.status == .warning)
        #expect(partial.problem?.contains("Command-line Tools") == true)
        #expect(DoctorParser.androidCheck(root: "/sdk") { _ in true }.status == .ok)
    }

    @Test("Ruang disk dan tool opsional")
    func diskAndTools() {
        #expect(DoctorParser.diskCheck(freeBytes: 123_000_000_000).status == .ok)
        #expect(DoctorParser.diskCheck(freeBytes: 30_000_000_000).status == .warning)
        #expect(DoctorParser.diskCheck(freeBytes: 5_000_000_000).fix == .openStorage)
        let optional = DoctorParser.toolCheck(id: "node", title: "Node.js", symbol: "x", path: nil, version: nil,
                                              required: false, install: nil, missingAdvice: "")
        #expect(optional.status == .info)
        let found = DoctorParser.toolCheck(id: "git", title: "Git", symbol: "x", path: "/usr/bin/git", version: "2.54.0",
                                           required: true, install: nil, missingAdvice: "")
        #expect(found.detail == "2.54.0 · /usr/bin")
    }
}

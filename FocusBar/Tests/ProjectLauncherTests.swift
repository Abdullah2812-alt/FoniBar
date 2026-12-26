//
//  ProjectLauncherTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Project Launcher")
struct ProjectLauncherTests {
    @Test("Path project dari riwayat Xcode: dipotong ke bundle, tanpa Pods dan duplikat")
    func xcodeHistory() {
        let strings = [
            "file:///Users/x/Documents/App%20Mac/FocusBar.xcodeproj",
            "file:///Users/x/Documents/App%20Mac/FocusBar.xcodeproj/project.xcworkspace",
            "file:///Users/x/Work/ios/Runner.xcworkspace/contents.xcworkspacedata",
            "file:///Users/x/Work/ios/Pods/Pods.xcodeproj",
            "file:///Users/x/Work/Sources/Main.swift",
            "bukan url",
        ]
        #expect(ProjectScanner.xcodePaths(fromHistory: strings) == [
            "/Users/x/Documents/App Mac/FocusBar.xcodeproj",
            "/Users/x/Work/ios/Runner.xcworkspace",
        ])
    }

    @Test("String di plist bersarang ikut terbaca")
    func nestedStrings() {
        let plist: [String: Any] = ["a": ["b", ["c": "d"]], "e": 1]
        #expect(Set(ProjectScanner.strings(in: plist)) == ["b", "d"])
    }

    @Test("workspace.json VS Code: folder atau file .code-workspace")
    func vscode() {
        #expect(ProjectScanner.vscodeFolder(fromWorkspaceJSON: Data(#"{"folder":"file:///Users/x/My%20App"}"#.utf8)) == "/Users/x/My App")
        #expect(ProjectScanner.vscodeFolder(fromWorkspaceJSON: Data(#"{"workspace":"file:///Users/x/mono/all.code-workspace"}"#.utf8)) == "/Users/x/mono")
        #expect(ProjectScanner.vscodeFolder(fromWorkspaceJSON: Data(#"{"folder":"vscode-remote://ssh/x"}"#.utf8)) == nil)
    }

    @Test("Tempat yang bukan project dilewati")
    func exclusions() {
        let home = "/Users/x"
        #expect(ProjectScanner.isExcluded("/Users/x", home: home))
        #expect(ProjectScanner.isExcluded("/Users/x/.cache/tuist/Manifests.xcworkspace", home: home))
        #expect(ProjectScanner.isExcluded("/Users/x/app/ios/Pods/Pods.xcodeproj", home: home))
        #expect(ProjectScanner.isExcluded("/private/tmp/a", home: home))
        #expect(!ProjectScanner.isExcluded("/Users/x/Documents/app", home: home))
    }

    @Test("Root mengikuti .git terdekat, tidak sampai home")
    func roots() {
        let gits: Set = ["/Users/x/mono/.git", "/Users/x/.git"]
        let exists = { gits.contains($0) }
        #expect(ProjectScanner.root(for: "/Users/x/mono/apps/mobile/ios", home: "/Users/x", exists: exists) == "/Users/x/mono")
        // .git di home (seperti Mac ini) tidak dianggap root project.
        #expect(ProjectScanner.root(for: "/Users/x/Documents/App", home: "/Users/x", exists: exists) == "/Users/x/Documents/App")
    }

    @Test("Jenis project dari file penanda")
    func kinds() {
        func kind(_ files: [String: [String]]) -> DevProject.Kind {
            ProjectScanner.kind(folders: ["/p"], exists: { path in
                let folder = (path as NSString).deletingLastPathComponent
                return files[folder]?.contains((path as NSString).lastPathComponent) == true
            }, contents: { files[$0] ?? [] })
        }
        #expect(kind(["/p": ["pubspec.yaml", "ios"], "/p/ios": ["Runner.xcworkspace"]]) == .flutter)
        #expect(kind(["/p": ["package.json", "ios", "app.json"], "/p/ios": ["App.xcworkspace"]]) == .reactNative)
        #expect(kind(["/p": ["App.xcodeproj"]]) == .ios)
        #expect(kind(["/p": ["Package.swift"]]) == .swiftPackage)
        #expect(kind(["/p": ["settings.gradle.kts"]]) == .android)
        #expect(kind(["/p": ["package.json"]]) == .node)
        #expect(kind(["/p": ["README.md"]]) == .folder)
    }

    @Test("Branch dari .git/HEAD")
    func branches() {
        #expect(ProjectScanner.branch(fromHEAD: "ref: refs/heads/feature/BRIMO-12-login\n") == "feature/BRIMO-12-login")
        #expect(ProjectScanner.branch(fromHEAD: "a1b2c3d4") == "(detached)")
        #expect(ProjectScanner.branch(fromHEAD: "") == nil)
    }

    @Test("Pencarian: awalan nama dulu, lalu isi nama, lalu path")
    func matching() {
        func project(_ path: String) -> DevProject {
            DevProject(root: URL(filePath: path), name: (path as NSString).lastPathComponent, kind: .ios,
                       lastOpened: .now, lastApp: "xcode", editorFolders: [:])
        }
        let list = [project("/w/mybri"), project("/w/bri-mobile"), project("/clients/bri/app"), project("/w/other")]
        #expect(ProjectScanner.match("bri", in: list).map(\.name) == ["bri-mobile", "mybri", "app"])
        #expect(ProjectScanner.match("", in: list).count == 4)
    }

    @Test(".xcodeproj dengan workspace di sebelahnya dibuka lewat workspace")
    func preferWorkspace() {
        let url = ProjectScanner.preferredXcodeFile(for: "/p/ios/Runner.xcodeproj") { _ in ["Runner.xcodeproj", "Runner.xcworkspace", "Podfile"] }
        #expect(url.path == "/p/ios/Runner.xcworkspace")
        #expect(ProjectScanner.preferredXcodeFile(for: "/p/App.xcodeproj") { _ in ["App.xcodeproj"] }.path == "/p/App.xcodeproj")
    }

    @Test("Nama generik diberi folder induk")
    func names() {
        #expect(ProjectScanner.displayName(for: "/Users/x/brimod-monorepo/ios") == "brimod-monorepo/ios")
        #expect(ProjectScanner.displayName(for: "/Users/x/FocusBar") == "FocusBar")
    }

    @Test("Folder git dari .git biasa dan dari file gitdir (submodule)")
    func gitDirectories() {
        let normal: [String: String] = ["/p/.git/HEAD": "ref: refs/heads/main"]
        #expect(ProjectScanner.gitDirectory(for: "/p", read: { normal[$0] }) == "/p/.git")
        let submodule: [String: String] = ["/mono/ios/.git": "gitdir: ../.git/modules/ios\n"]
        #expect(ProjectScanner.gitDirectory(for: "/mono/ios", read: { submodule[$0] }) == "/mono/.git/modules/ios")
        #expect(ProjectScanner.gitDirectory(for: "/none", read: { _ in nil }) == nil)
    }
}

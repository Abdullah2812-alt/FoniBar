//
//  GitParserTests.swift
//  FocusBarTests
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Parsing git")
struct GitParserTests {
    @Test("Status porcelain v2 lengkap")
    func fullStatus() {
        let output = """
        # branch.oid 4f1c2ab9e0d7c6b5a4f3e2d1c0b9a8f7e6d5c4b3
        # branch.head feature/LOGIN-123-add-otp
        # branch.upstream origin/feature/LOGIN-123-add-otp
        # branch.ab +2 -1
        1 .M N... 100644 100644 100644 aaa bbb Sources/App.swift
        1 M. N... 100644 100644 100644 aaa bbb Sources/View.swift
        2 R. N... 100644 100644 100644 aaa bbb R100 New.swift\tOld.swift
        u UU N... 100644 100644 100644 100644 aaa bbb ccc Conflict.swift
        ? Notes.md
        ? Scratch/
        ! build/
        """
        let status = GitParser.parseStatus(output)
        #expect(status.branch == "feature/LOGIN-123-add-otp")
        #expect(status.commit?.hasPrefix("4f1c2ab") == true)
        #expect(status.hasUpstream)
        #expect(status.ahead == 2)
        #expect(status.behind == 1)
        #expect(status.changed == 4)
        #expect(status.untracked == 2)
    }

    @Test("Repo baru tanpa upstream dan tanpa commit")
    func initialRepo() {
        let status = GitParser.parseStatus("""
        # branch.oid (initial)
        # branch.head main
        ? README.md
        """)
        #expect(status.branch == "main")
        #expect(status.commit == nil)
        #expect(!status.hasUpstream)
        #expect(status.ahead == 0)
        #expect(status.untracked == 1)
    }

    @Test("Detached HEAD")
    func detached() {
        let status = GitParser.parseStatus("# branch.oid abc1234\n# branch.head (detached)\n")
        #expect(status.branch == nil)
        #expect(status.commit == "abc1234")
    }

    @Test("Commit terakhir")
    func lastCommit() {
        let (subject, date) = GitParser.parseLastCommit("Fix crash saat login\u{0}1798250000")
        #expect(subject == "Fix crash saat login")
        #expect(date == Date(timeIntervalSince1970: 1_798_250_000))

        let (none, noDate) = GitParser.parseLastCommit("")
        #expect(none == nil && noDate == nil)
    }

    @Test("Judul tugas dari nama branch", arguments: [
        ("feature/LOGIN-123-add-otp", "LOGIN-123 add otp"),
        ("bugfix/brimo-4521-crash-transfer", "BRIMO-4521 crash transfer"),
        ("fix/crash_on_launch", "Crash on launch"),
        ("users/yanda/feature/dark-mode", "Dark mode"),
        ("add-2-buttons", "Add 2 buttons"),
        ("JIRA-9", "JIRA-9"),
    ])
    func taskTitle(branch: String, expected: String) {
        #expect(GitParser.taskTitle(fromBranch: branch) == expected)
    }

    @Test("Branch utama tidak jadi tugas", arguments: ["main", "master", "develop", "Dev"])
    func mainBranches(branch: String) {
        #expect(GitParser.taskTitle(fromBranch: branch) == nil)
    }

    @Test("Folder project dari path workspace Xcode", arguments: [
        ("/Users/x/App/App.xcodeproj", "/Users/x/App"),
        ("/Users/x/App/App.xcodeproj/project.xcworkspace", "/Users/x/App"),
        ("/Users/x/Mono/ios/App.xcworkspace", "/Users/x/Mono/ios"),
        ("/Users/x/Pkg/Package.swift", "/Users/x/Pkg"),
        ("/Users/x/Pkg", "/Users/x/Pkg"),
    ])
    func projectDirectory(path: String, expected: String) {
        #expect(GitService.projectDirectory(forWorkspacePath: path).path == expected)
    }

    @Test("Perintah branch")
    func branchCommand() {
        #expect(Command("branch") == .branchTask)
        #expect(Command("branch baru untuk login") == .task("branch baru untuk login"))
    }
}

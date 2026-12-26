//
//  SnippetTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Command Snippets")
struct SnippetTests {
    @Test("Variabel diisi dan dikutip; yang bukan variabel dibiarkan")
    func expand() {
        let values = ["project": "/Users/me/My App", "branch": "feature/login"]
        let result = SnippetExpander.expand("cd {project} && git push -u origin {branch}", values: values)
        #expect(result.command == "cd '/Users/me/My App' && git push -u origin 'feature/login'")
        #expect(result.missing.isEmpty)

        let shell = SnippetExpander.expand("echo ${HOME} {foo} {", values: [:])
        #expect(shell.command == "echo ${HOME} {foo} {")
        #expect(shell.missing.isEmpty)

        let missing = SnippetExpander.expand("git push origin {branch} {branch}", values: [:])
        #expect(missing.missing == ["branch"])
        #expect(SnippetExpander.usedVariables(in: "cd {project}; pbcopy {clipboard}") == ["project", "clipboard"])
    }

    @Test("Quoting aman di zsh: spasi, kutip, $, ; dan backtick tetap teks biasa")
    func quotingRoundTrip() async {
        let tricky = #"it's "quoted" $HOME; echo disisipkan `date`"#
        let command = SnippetExpander.expand("print -r -- {clipboard}", values: ["clipboard": tricky]).command
        let result = await Shell.run("/bin/zsh", ["-f", "-c", command])
        #expect(result.succeeded)
        #expect(result.text == tricky)
    }

    @Test("Skrip .command: pindah folder, cetak, jalankan, lalu shell interaktif")
    func script() async throws {
        let script = SnippetExpander.script(command: "echo halo 100%", directory: "/tmp/a b")
        let lines = script.split(separator: "\n").map(String.init)
        #expect(lines.first == "#!/bin/zsh -l")
        #expect(lines.contains("cd '/tmp/a b' || exit 1"))
        #expect(lines.contains("print -r -- 'echo halo 100%'"))
        #expect(lines.last == "exec zsh -l")
        #expect(!SnippetExpander.script(command: "ls", directory: nil).contains("cd "))

        // Jalankan tanpa clear dan tanpa shell interaktif di akhir.
        let folder = FileManager.default.temporaryDirectory.appending(path: "snip test \(UUID().uuidString.prefix(4))")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let body = SnippetExpander.script(command: "pwd", directory: folder.path)
            .replacingOccurrences(of: "exec zsh -l\n", with: "")
            .replacingOccurrences(of: "clear\n", with: "")
        let result = await Shell.run("/bin/zsh", ["-f", "-c", body], timeout: 10)
        #expect(result.succeeded)
        #expect(result.text.hasSuffix(folder.resolvingSymlinksInPath().path) || result.text.hasSuffix(folder.path))
    }

    @Test("Pencarian: semua kata harus cocok, yang sering dipakai di atas")
    func match() {
        var pod = CommandSnippet(name: "Pod install", command: "pod install")
        let repo = CommandSnippet(name: "Pod install (update repo)", command: "pod install --repo-update")
        let flutter = CommandSnippet(name: "Flutter bersih", command: "flutter clean && flutter pub get")
        #expect(SnippetExpander.match("pod", in: [flutter, repo, pod]).count == 2)
        #expect(SnippetExpander.match("pod repo", in: [flutter, repo, pod]).map(\.name) == ["Pod install (update repo)"])
        #expect(SnippetExpander.match("pub", in: [flutter, repo, pod]).map(\.name) == ["Flutter bersih"])
        pod.useCount = 5
        #expect(SnippetExpander.match("", in: [flutter, repo, pod]).first?.name == "Pod install")
        #expect(SnippetExpander.match("install", in: [repo, pod]).first?.name == "Pod install")
    }

    @MainActor @Test("Simpan, muat ulang, hapus (file sementara, bukan data asli)")
    func persistence() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "snippets-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }

        let first = SnippetLibrary(fileURL: file)
        first.load()
        #expect(first.snippets == CommandSnippet.defaults)
        var custom = CommandSnippet(name: "Deploy", command: "fastlane beta", directory: .fixed("/tmp"))
        custom.lastUsed = Date(timeIntervalSince1970: 1_800_000_000)
        first.upsert(custom)

        let second = SnippetLibrary(fileURL: file)
        second.load()
        #expect(second.snippets.count == CommandSnippet.defaults.count + 1)
        #expect(second.snippets.last == custom)
        second.delete(custom)

        let third = SnippetLibrary(fileURL: file)
        third.load()
        #expect(third.snippets == CommandSnippet.defaults)

        // File rusak tidak ditimpa contoh bawaan.
        try Data("bukan json".utf8).write(to: file)
        let broken = SnippetLibrary(fileURL: file)
        broken.load()
        #expect(broken.snippets.isEmpty)
        #expect(try String(contentsOf: file, encoding: .utf8) == "bukan json")
    }

    @Test("Quick Capture: snip dan run")
    func command() {
        #expect(Command("snip pod") == .snippet(query: "pod", run: false))
        #expect(Command("run flutter bersih") == .snippet(query: "flutter bersih", run: true))
        #expect(Command("snip") == .dashboard(.snippets))
        #expect(Command("buka snippet") == .dashboard(.snippets))
        if case .incomplete = Command("run") {} else { Issue.record("run tanpa nama harus belum lengkap") }
    }
}

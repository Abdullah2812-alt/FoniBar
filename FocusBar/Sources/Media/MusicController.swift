//
//  MusicController.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit

/// Mengendalikan Apple Music dan Spotify lewat AppleScript (Apple Events).
/// Keduanya punya kamus AppleScript yang hampir sama.
nonisolated enum MusicController {
    enum Command: Sendable {
        case playPause, next, previous

        var verb: String {
            switch self {
            case .playPause: "playpause"
            case .next: "next track"
            case .previous: "previous track"
            }
        }
    }

    static let supported: Set<String> = ["com.apple.Music", "com.spotify.client"]

    static func supports(_ bundleID: String) -> Bool { supported.contains(bundleID) }

    /// Kalau izin belum pernah ditanya, macOS menampilkan dialog di sini; aman karena
    /// selalu dipicu klik tombol oleh user.
    static func send(_ command: Command, to bundleID: String) async {
        guard supports(bundleID) else { return }
        _ = await run("tell application id \"\(bundleID)\" to \(command.verb)")
    }

    /// Lagu yang sedang aktif, untuk saat FocusBar dibuka ketika musik sudah diputar
    /// (notifikasi Music/Spotify hanya dikirim saat ada perubahan).
    static func currentTrack(bundleID: String) async -> MusicTrack? {
        guard supports(bundleID) else { return nil }
        // Spotify menyediakan URL cover; Music tidak, cover-nya diambil terpisah.
        let artwork = bundleID == "com.spotify.client" ? " & linefeed & (artwork url of t)" : ""
        let source = """
        tell application id "\(bundleID)"
            if player state is stopped then return "stopped"
            set t to current track
            return (player state as string) & linefeed & (name of t) & linefeed & (artist of t)\(artwork)
        end tell
        """
        guard let output = await run(source)?.text else { return nil }
        return MusicTrack(scriptOutput: output)
    }

    /// Cover album dari Apple Music (data gambar mentah). Lagu streaming yang tidak
    /// punya artwork lokal mengembalikan nil.
    static func musicArtwork() async -> Data? {
        await run("tell application id \"com.apple.Music\" to get raw data of artwork 1 of current track")?.data
    }

    /// `NSAppleEventDescriptor` tidak Sendable, jadi isinya dibaca di dalam task
    /// dan yang keluar hanya teks/data.
    private struct ScriptResult: Sendable {
        var text: String?
        var data: Data
    }

    private static func run(_ source: String) async -> ScriptResult? {
        await Task.detached(priority: .userInitiated) { () -> ScriptResult? in
            guard let script = NSAppleScript(source: source) else { return nil }
            var error: NSDictionary?
            let result = script.executeAndReturnError(&error)
            return error == nil ? ScriptResult(text: result.stringValue, data: result.data) : nil
        }.value
    }
}

/// Hasil `currentTrack`: baris status, judul, artis, dan (Spotify) URL cover.
nonisolated struct MusicTrack: Equatable, Sendable {
    var isPlaying: Bool
    var title: String?
    var artist: String?
    var artworkURL: URL?

    init(isPlaying: Bool, title: String?, artist: String?, artworkURL: URL? = nil) {
        self.isPlaying = isPlaying
        self.title = title
        self.artist = artist
        self.artworkURL = artworkURL
    }

    init?(scriptOutput: String) {
        let lines = scriptOutput.components(separatedBy: "\n")
        guard let state = lines.first, state != "stopped", lines.count >= 3 else { return nil }
        func value(_ index: Int) -> String? {
            guard lines.indices.contains(index) else { return nil }
            let text = lines[index].trimmingCharacters(in: .whitespaces)
            return text.isEmpty || text == "missing value" ? nil : text
        }
        // AppleScript mengembalikan "playing" atau kode «constant ****kPSP».
        isPlaying = state == "playing" || state.contains("kPSP")
        title = value(1)
        artist = value(2)
        artworkURL = value(3).flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
    }
}

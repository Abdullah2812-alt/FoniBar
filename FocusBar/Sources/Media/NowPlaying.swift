//
//  NowPlaying.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

nonisolated struct NowPlaying: Equatable, Sendable {
    enum Source: Equatable, Sendable {
        case music, spotify, browser, app

        init(bundleID: String) {
            switch bundleID {
            case "com.apple.Music": self = .music
            case "com.spotify.client": self = .spotify
            default: self = NowPlayingParser.browsers.contains(bundleID) ? .browser : .app
            }
        }
    }

    var bundleID: String
    var appName: String
    var title: String?
    var artist: String?
    /// Situs media yang dikenali di tab browser (YouTube, SoundCloud, ...).
    var site: MediaSite?
    var isPlaying: Bool

    var source: Source { Source(bundleID: bundleID) }

    /// Baris kedua di notch: artis, nama situs, atau nama app.
    var subtitle: String {
        if let artist, !artist.isEmpty { return artist }
        if let site { return site.name }
        return appName
    }
}

nonisolated enum MediaSite: String, Equatable, Sendable, CaseIterable {
    case youtube, youtubeMusic, spotify, soundcloud, twitch, netflix

    var name: String {
        switch self {
        case .youtube: "YouTube"
        case .youtubeMusic: "YouTube Music"
        case .spotify: "Spotify Web"
        case .soundcloud: "SoundCloud"
        case .twitch: "Twitch"
        case .netflix: "Netflix"
        }
    }

    /// Akhiran yang ditambahkan situs ke judul tab.
    var titleSuffixes: [String] {
        switch self {
        case .youtube: [" - YouTube"]
        case .youtubeMusic: [" - YouTube Music"]
        case .spotify: [" | Spotify"]
        case .soundcloud: [" | Listen online for free on SoundCloud", " | SoundCloud"]
        case .twitch: [" - Twitch"]
        case .netflix: [" - Netflix", " | Netflix"]
        }
    }

    init?(url: URL) {
        guard let host = url.host()?.lowercased() else { return nil }
        let path = url.path()
        func matches(_ domain: String) -> Bool { host == domain || host.hasSuffix("." + domain) }

        if matches("music.youtube.com") {
            self = .youtubeMusic
        } else if matches("youtube.com") || host == "youtu.be" {
            // Halaman beranda/pencarian YouTube tidak memutar apa-apa.
            guard path.hasPrefix("/watch") || path.hasPrefix("/shorts") || path.hasPrefix("/live") || host == "youtu.be" else { return nil }
            self = .youtube
        } else if matches("open.spotify.com") {
            self = .spotify
        } else if matches("soundcloud.com") {
            self = .soundcloud
        } else if matches("twitch.tv") {
            self = .twitch
        } else if matches("netflix.com") {
            guard path.hasPrefix("/watch") else { return nil }
            self = .netflix
        } else {
            return nil
        }
    }
}

nonisolated struct TrackInfo: Equatable, Sendable {
    var title: String?
    var artist: String?
    var isPlaying: Bool
}

nonisolated enum NowPlayingParser {
    static let browsers: Set<String> = Set(BrowserBridge.supported.keys).union(["org.mozilla.firefox"])

    /// App selain browser yang dianggap pemutar media. App lain (Slack, Zoom, Xcode)
    /// sering bersuara singkat dan tidak perlu tampil di notch.
    static let mediaApps: Set<String> = [
        "com.apple.Music", "com.spotify.client", "com.apple.podcasts", "com.apple.TV",
        "com.apple.QuickTimePlayerX", "org.videolan.vlc", "com.colliderli.iina",
        "com.tidal.desktop", "com.deezer.deezer-desktop",
    ]

    static func isMediaSource(_ bundleID: String) -> Bool {
        mediaApps.contains(bundleID) || browsers.contains(bundleID)
    }

    /// Urutan prioritas kalau beberapa app bersuara bersamaan: app musik dulu, lalu browser.
    static func preferred(_ bundleIDs: Set<String>) -> String? {
        let candidates = bundleIDs.filter(isMediaSource)
        return candidates.min { rank($0) < rank($1) || (rank($0) == rank($1) && $0 < $1) }
    }

    /// Berapa lama suara harus terus terdengar sebelum notch menampilkannya. Browser tanpa
    /// tab media yang dikenali (iklan, bunyi situs, AudioContext diam) butuh jauh lebih lama.
    static func confirmDelay(bundleID: String, hasMediaTab: Bool) -> TimeInterval {
        browsers.contains(bundleID) && !hasMediaTab ? 8 : 0.9
    }

    private static func rank(_ bundleID: String) -> Int {
        switch bundleID {
        case "com.apple.Music", "com.spotify.client": 0
        case _ where mediaApps.contains(bundleID): 1
        default: 2
        }
    }

    /// userInfo dari `com.apple.Music.playerInfo` dan `com.spotify.client.PlaybackStateChanged`
    /// memakai kunci yang sama.
    static func track(from info: [AnyHashable: Any]) -> TrackInfo? {
        guard let state = info["Player State"] as? String else { return nil }
        let title = (info["Name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let artist = (info["Artist"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return TrackInfo(title: title, artist: artist, isPlaying: state == "Playing")
    }

    static func mediaTab(in tabs: [(title: String, url: String)]) -> (title: String, site: MediaSite)? {
        for tab in tabs {
            guard let url = URL(string: tab.url), let site = MediaSite(url: url) else { continue }
            return (cleanTitle(tab.title, site: site), site)
        }
        return nil
    }

    /// "(3) ▶ Lofi beats - YouTube" → "Lofi beats".
    static func cleanTitle(_ raw: String, site: MediaSite) -> String {
        var title = raw.trimmingCharacters(in: .whitespaces)
        // Jumlah notifikasi YouTube di depan judul.
        if let match = title.firstMatch(of: /^\(\d+\+?\)\s*/) {
            title.removeSubrange(match.range)
        }
        for prefix in ["▶ ", "▶︎ ", "🔊 "] where title.hasPrefix(prefix) {
            title.removeFirst(prefix.count)
        }
        for suffix in site.titleSuffixes where title.hasSuffix(suffix) {
            title.removeLast(suffix.count)
        }
        return title.trimmingCharacters(in: .whitespaces)
    }

    /// Output AppleScript: baris bergantian judul lalu URL.
    static func parseTabList(_ output: String) -> [(title: String, url: String)] {
        let lines = output.components(separatedBy: "\n")
        return stride(from: 0, to: lines.count - 1, by: 2).map { (lines[$0], lines[$0 + 1]) }
    }
}

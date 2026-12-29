//
//  NowPlayingTests.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Testing
@testable import FocusBar

@Suite("Now Playing")
struct NowPlayingTests {
    @Test("Notifikasi Apple Music / Spotify jadi info lagu")
    func trackFromNotification() {
        let playing = NowPlayingParser.track(from: ["Name": "Blinding Lights", "Artist": "The Weeknd", "Player State": "Playing"])
        #expect(playing == TrackInfo(title: "Blinding Lights", artist: "The Weeknd", isPlaying: true))

        let paused = NowPlayingParser.track(from: ["Name": "", "Player State": "Paused"])
        #expect(paused == TrackInfo(title: nil, artist: nil, isPlaying: false))

        #expect(NowPlayingParser.track(from: ["Name": "x"]) == nil)
    }

    @Test("Situs media dikenali dari URL", arguments: [
        ("https://www.youtube.com/watch?v=abc", MediaSite.youtube),
        ("https://youtube.com/shorts/abc", .youtube),
        ("https://youtu.be/abc", .youtube),
        ("https://music.youtube.com/watch?v=abc", .youtubeMusic),
        ("https://open.spotify.com/track/1", .spotify),
        ("https://soundcloud.com/artist/song", .soundcloud),
        ("https://www.twitch.tv/someone", .twitch),
        ("https://www.netflix.com/watch/123", .netflix),
    ])
    func siteFromURL(url: String, expected: MediaSite) {
        #expect(MediaSite(url: URL(string: url)!) == expected)
    }

    @Test("Halaman yang tidak memutar apa-apa diabaikan", arguments: [
        "https://www.youtube.com/", "https://www.youtube.com/results?search_query=lofi",
        "https://www.netflix.com/browse", "https://github.com/apple/swift",
    ])
    func nonMediaPages(url: String) {
        #expect(MediaSite(url: URL(string: url)!) == nil)
    }

    @Test("Judul tab dibersihkan")
    func cleanTitles() {
        #expect(NowPlayingParser.cleanTitle("(3) Lofi beats to code to - YouTube", site: .youtube) == "Lofi beats to code to")
        #expect(NowPlayingParser.cleanTitle("(99+) ▶ Live set - YouTube", site: .youtube) == "Live set")
        #expect(NowPlayingParser.cleanTitle("Song - YouTube Music", site: .youtubeMusic) == "Song")
        #expect(NowPlayingParser.cleanTitle("Stream X by Y | Listen online for free on SoundCloud", site: .soundcloud) == "Stream X by Y")
        // Judul yang memang mengandung tanda kurung tidak ikut terpotong.
        #expect(NowPlayingParser.cleanTitle("Song (Remix) - YouTube", site: .youtube) == "Song (Remix)")
    }

    @Test("Tab media pertama yang dipilih, tab biasa dilewati")
    func mediaTabFromList() {
        let output = "GitHub\nhttps://github.com\n(2) Lofi - YouTube\nhttps://www.youtube.com/watch?v=1\nSpotify\nhttps://open.spotify.com/\n"
        let tabs = NowPlayingParser.parseTabList(output)
        #expect(tabs.count == 3)
        let tab = NowPlayingParser.mediaTab(in: tabs)
        #expect(tab?.title == "Lofi")
        #expect(tab?.site == .youtube)
    }

    @Test("Prioritas: app musik dulu, lalu browser; app lain diabaikan")
    func preferredSource() {
        #expect(NowPlayingParser.preferred(["com.apple.Safari", "com.spotify.client"]) == "com.spotify.client")
        #expect(NowPlayingParser.preferred(["com.tinyspeck.slackmacgap", "com.google.Chrome"]) == "com.google.Chrome")
        #expect(NowPlayingParser.preferred(["com.tinyspeck.slackmacgap", "us.zoom.xos"]) == nil)
        #expect(NowPlayingParser.preferred([]) == nil)
    }

    @Test("Baris kedua: artis, lalu nama situs, lalu nama app")
    func subtitle() {
        var media = NowPlaying(bundleID: "com.apple.Safari", appName: "Safari", isPlaying: true)
        #expect(media.subtitle == "Safari")
        media.site = .youtube
        #expect(media.subtitle == "YouTube")
        media.artist = "Lofi Girl"
        #expect(media.subtitle == "Lofi Girl")
        #expect(media.source == .browser)
    }
}

@Suite("Kontrol musik")
struct MusicControllerTests {
    @Test("Output AppleScript Apple Music jadi info lagu")
    func musicOutput() {
        let track = MusicTrack(scriptOutput: "playing\nBlinding Lights\nThe Weeknd")
        #expect(track == MusicTrack(isPlaying: true, title: "Blinding Lights", artist: "The Weeknd"))
    }

    @Test("Spotify menyertakan URL cover; hanya https yang diterima")
    func spotifyArtwork() {
        let track = MusicTrack(scriptOutput: "paused\nSong\nArtist\nhttps://i.scdn.co/image/abc")
        #expect(track?.isPlaying == false)
        #expect(track?.artworkURL == URL(string: "https://i.scdn.co/image/abc"))
        #expect(MusicTrack(scriptOutput: "paused\nSong\nArtist\nfile:///etc/passwd")?.artworkURL == nil)
    }

    @Test("Status berupa kode konstanta dan nilai kosong tetap terbaca")
    func constantsAndMissingValues() {
        let track = MusicTrack(scriptOutput: "«constant ****kPSP»\nSong\nmissing value")
        #expect(track?.isPlaying == true)
        #expect(track?.artist == nil)
    }

    @Test("Berhenti atau output rusak jadi nil")
    func stoppedOrInvalid() {
        #expect(MusicTrack(scriptOutput: "stopped") == nil)
        #expect(MusicTrack(scriptOutput: "playing") == nil)
    }

    @Test("Hanya Music dan Spotify yang punya tombol kontrol")
    func supportedApps() {
        #expect(MusicController.supports("com.apple.Music"))
        #expect(MusicController.supports("com.spotify.client"))
        #expect(!MusicController.supports("com.apple.Safari"))
    }
}

@Suite("Warna animasi")
struct MediaColorTests {
    @Test("Otomatis dan nilai rusak memakai warna sumber")
    func automatic() {
        #expect(MediaColor.color(from: MediaColor.automatic) == nil)
        #expect(MediaColor.color(from: "bukan warna") == nil)
        #expect(MediaColor.color(from: "#FF9500") != nil)
    }

    @Test("Warna jadi hex dan kembali lagi tanpa berubah", arguments: MediaColor.presets.map(\.hex))
    func roundTrip(hex: String) throws {
        let color = try #require(MediaColor.color(from: hex))
        #expect(MediaColor.hex(from: color) == hex)
    }

    @Test("Preset dikenali tanpa peduli huruf besar/kecil")
    func presets() {
        #expect(MediaColor.isPreset("#ff9500"))
        #expect(!MediaColor.isPreset("#123456"))
    }
}

@Suite struct NowPlayingConfirmDelayTests {
    @Test("Notifikasi WhatsApp Web tidak memunculkan notch musik")
    func browserNeedsMediaTab() throws {
        #expect(NowPlayingParser.confirmDelay(bundleID: "com.apple.Safari", tab: .noMedia) == nil)
        #expect(NowPlayingParser.confirmDelay(bundleID: "com.google.Chrome", tab: .noMedia) == nil)
        #expect(try #require(NowPlayingParser.confirmDelay(bundleID: "com.apple.Safari", tab: .media)) < 1)
    }

    @Test("Tanpa izin baca tab, browser harus bersuara lebih lama dari sisa audio WebKit")
    func browserWithoutPermission() throws {
        #expect(try #require(NowPlayingParser.confirmDelay(bundleID: "com.apple.Safari", tab: .unknown)) > 15.5)
    }

    @Test("App musik tetap langsung tampil")
    func mediaApps() throws {
        for id in ["com.spotify.client", "com.apple.Music", "org.videolan.vlc"] {
            #expect(try #require(NowPlayingParser.confirmDelay(bundleID: id, tab: .unknown)) < 1)
        }
    }
}

@MainActor @Suite struct NowPlayingHideTests {
    private let vlc = "org.videolan.vlc"
    private let browser = "org.mozilla.firefox"

    private func monitor(running: Set<String>) -> NowPlayingMonitor {
        let monitor = NowPlayingMonitor()
        monitor.isRunning = { running.contains($0) }
        return monitor
    }

    @Test("Pause tetap menyembunyikan notch walau browser masih bersisa suara",
          .enabled(if: UserDefaults.standard.object(forKey: "showNowPlaying") as? Bool ?? true))
    func pauseWhileBrowserLingers() async {
        let monitor = monitor(running: [vlc, browser])
        let start = Date()
        await monitor.update(playing: [vlc], now: start)
        await monitor.update(playing: [vlc], now: start + 1)
        #expect(monitor.current?.bundleID == vlc)

        for second in 2...6 {
            await monitor.update(playing: [browser], now: start + Double(second))
        }
        #expect(monitor.current == nil)
    }

    @Test("Menutup app pemutar langsung menyembunyikan notch",
          .enabled(if: UserDefaults.standard.object(forKey: "showNowPlaying") as? Bool ?? true))
    func closingApp() async {
        var running: Set<String> = [vlc]
        let monitor = NowPlayingMonitor()
        monitor.isRunning = { running.contains($0) }
        let start = Date()
        await monitor.update(playing: [vlc], now: start)
        await monitor.update(playing: [vlc], now: start + 1)
        #expect(monitor.current?.bundleID == vlc)

        running = []
        await monitor.update(playing: [], now: start + 1.5)
        #expect(monitor.current == nil)
    }
}

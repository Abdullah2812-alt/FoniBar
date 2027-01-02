//
//  NowPlayingMonitor.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Observation

@Observable
final class NowPlayingMonitor {
    private(set) var current: NowPlaying?
    private(set) var artwork: NSImage?

    var supportsControls: Bool {
        current.map { MusicController.supports($0.bundleID) } ?? false
    }

    @ObservationIgnored private var artworkKey: String?
    @ObservationIgnored private var artworkTask: Task<Void, Never>?
    @ObservationIgnored private var fetchedInitial: Set<String> = []

    @ObservationIgnored private var tracks: [String: TrackInfo] = [:]
    @ObservationIgnored private var browserTab: [String: (title: String, site: MediaSite)] = [:]
    @ObservationIgnored private var canReadTabs: Set<String> = []
    @ObservationIgnored private var lastTabFetch: [String: Date] = [:]
    @ObservationIgnored private var candidate: String?
    @ObservationIgnored private var candidateSince = Date.distantPast
    @ObservationIgnored private var lastHeard = Date.distantPast
    @ObservationIgnored private var poller: Task<Void, Never>?
    @ObservationIgnored var isRunning: (String) -> Bool = {
        !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty
    }
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    private let grace: TimeInterval = 3

    func start() {
        guard poller == nil else { return }
        let center = DistributedNotificationCenter.default()
        for (name, bundleID) in [("com.apple.Music.playerInfo", "com.apple.Music"),
                                 ("com.spotify.client.PlaybackStateChanged", "com.spotify.client")] {
            observers.append(center.addObserver(forName: .init(name), object: nil, queue: .main) { [weak self] note in
                guard let info = note.userInfo, let track = NowPlayingParser.track(from: info) else { return }
                Task { @MainActor in self?.trackChanged(track, bundleID: bundleID) }
            })
        }
        poller = Task { [weak self] in
            while !Task.isCancelled {
                let playing = await Task.detached(priority: .utility) { AudioActivity.playingApps() }.value
                await self?.update(playing: playing)
                try? await Task.sleep(for: .seconds(1), tolerance: .milliseconds(300))
            }
        }
    }

    func send(_ command: MusicController.Command) {
        guard let media = current, MusicController.supports(media.bundleID) else { return }
        if command == .playPause { current?.isPlaying.toggle() }
        Task {
            await MusicController.send(command, to: media.bundleID)
            // Izin mungkin baru saja diberikan: muat ulang lagu & cover.
            fetchedInitial.remove(media.bundleID)
            artworkKey = nil
            try? await Task.sleep(for: .milliseconds(600))
            await refreshTrack(bundleID: media.bundleID)
        }
    }

    func stop() {
        poller?.cancel()
        poller = nil
        observers.forEach(DistributedNotificationCenter.default().removeObserver)
        observers = []
        current = nil
    }

    func activateSource() {
        guard let bundleID = current?.bundleID else { return }
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.activate()
    }

    private func trackChanged(_ track: TrackInfo, bundleID: String) {
        tracks[bundleID] = track
        if current?.bundleID == bundleID {
            current?.title = track.title
            current?.artist = track.artist
            current?.isPlaying = track.isPlaying
        }
    }

    func update(playing: Set<String>, now: Date = .now) async {
        guard Preferences.showNowPlaying else {
            if current != nil { current = nil }
            return
        }
        if let shown = current?.bundleID, !isRunning(shown) {
            hide()
        }

        let audible = playing.filter { tracks[$0]?.isPlaying != false }
        guard let bundleID = await confirmed(NowPlayingParser.preferred(audible), now: now) else {
            let silence = now.timeIntervalSince(lastHeard)
            if silence > grace {
                hide()
            } else if silence > 1, current?.isPlaying == true {
                current?.isPlaying = false
            }
            return
        }
        lastHeard = now

        var next = NowPlaying(
            bundleID: bundleID,
            appName: NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.localizedName ?? bundleID,
            isPlaying: true
        )
        switch next.source {
        case .music, .spotify:
            if !fetchedInitial.contains(bundleID) {
                fetchedInitial.insert(bundleID)
                await refreshTrack(bundleID: bundleID)
            }
            if let track = tracks[bundleID] {
                next.title = track.title
                next.artist = track.artist
            }
        case .browser:
            await refreshBrowserTab(bundleID: bundleID, now: now)
            if let tab = browserTab[bundleID] {
                next.title = tab.title
                next.site = tab.site
            }
        case .app:
            break
        }
        if next != current { current = next }
        updateArtwork(for: next)
    }

    private func confirmed(_ heard: String?, now: Date) async -> String? {
        guard let heard else {
            candidate = nil
            return nil
        }
        let isBrowser = NowPlayingParser.browsers.contains(heard)
        if isBrowser {
            await refreshBrowserTab(bundleID: heard, now: now)
        }
        let tab: NowPlayingParser.TabKnowledge = browserTab[heard] != nil ? .media
            : canReadTabs.contains(heard) ? .noMedia : .unknown
        if current?.bundleID == heard {
            return isBrowser && tab == .noMedia ? nil : heard
        }
        if candidate != heard {
            candidate = heard
            candidateSince = now
        }
        guard let delay = NowPlayingParser.confirmDelay(bundleID: heard, tab: tab),
              now.timeIntervalSince(candidateSince) >= delay else { return nil }
        return heard
    }

    private func hide() {
        if current != nil { current = nil }
        if artwork != nil { artwork = nil }
        artworkKey = nil
    }

    private func refreshTrack(bundleID: String) async {
        guard await PermissionCenter.automationState(bundleID: bundleID, ask: false) == .granted,
              let track = await MusicController.currentTrack(bundleID: bundleID) else { return }
        tracks[bundleID] = TrackInfo(title: track.title, artist: track.artist, isPlaying: track.isPlaying)
        if current?.bundleID == bundleID {
            current?.title = track.title
            current?.artist = track.artist
        }
        spotifyArtworkURL = track.artworkURL
    }

    @ObservationIgnored private var spotifyArtworkURL: URL?

    private func updateArtwork(for media: NowPlaying) {
        guard MusicController.supports(media.bundleID), let title = media.title else {
            if artwork != nil { artwork = nil }
            artworkKey = nil
            return
        }
        let key = "\(media.bundleID)|\(title)|\(media.artist ?? "")"
        guard key != artworkKey else { return }
        artworkKey = key
        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            guard await PermissionCenter.automationState(bundleID: media.bundleID, ask: false) == .granted else {
                self?.artwork = nil
                return
            }
            let data: Data?
            if media.bundleID == "com.spotify.client" {
                // URL cover dibaca ulang karena notifikasi Spotify tidak menyertakannya.
                await self?.refreshTrack(bundleID: media.bundleID)
                if let url = self?.spotifyArtworkURL {
                    data = try? await URLSession.shared.data(from: url).0
                } else {
                    data = nil
                }
            } else {
                data = await MusicController.musicArtwork()
            }
            guard !Task.isCancelled, self?.artworkKey == key else { return }
            self?.artwork = data.flatMap(NSImage.init(data:))
        }
    }

    private func refreshBrowserTab(bundleID: String, now: Date) async {
        if let last = lastTabFetch[bundleID], now.timeIntervalSince(last) < 10 { return }
        lastTabFetch[bundleID] = now
        guard await PermissionCenter.automationState(bundleID: bundleID, ask: false) == .granted else {
            browserTab[bundleID] = nil
            canReadTabs.remove(bundleID)
            return
        }
        canReadTabs.insert(bundleID)
        let tabs = await BrowserBridge.allTabs(bundleID: bundleID)
        browserTab[bundleID] = NowPlayingParser.mediaTab(in: tabs)
    }
}

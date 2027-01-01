//
//  NowPlayingViews.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftUI

extension NowPlaying {
    var tint: Color {
        switch source {
        case .music: Color(red: 0.98, green: 0.24, blue: 0.36)
        case .spotify: Color(red: 0.12, green: 0.84, blue: 0.38)
        case .browser:
            switch site {
            case .youtube, .youtubeMusic, .netflix: Color(red: 1, green: 0.2, blue: 0.2)
            case .spotify: Color(red: 0.12, green: 0.84, blue: 0.38)
            case .soundcloud: .orange
            case .twitch: .purple
            case nil: .white
            }
        case .app: .white
        }
    }

    var icon: NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSImage(systemSymbolName: "music.note", accessibilityDescription: nil) ?? NSImage()
    }
}

/// Bukan level audio sungguhan (itu butuh izin rekam), tapi gelombang sinus dengan kecepatan
/// berbeda supaya tidak terlihat berulang.
struct EqualizerView: View {
    var isPlaying: Bool
    var tint: Color
    var bars = 4
    var height: CGFloat = 14

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let speeds: [Double] = [5.1, 7.3, 4.2, 6.4, 5.7]
    private let offsets: [Double] = [0, 1.7, 3.1, 0.9, 2.4]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isPlaying || reduceMotion)) { context in
            // Kurangi gerakan: batang berhenti di satu pose.
            let time = reduceMotion ? MediaAnimationView.stillTime : context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2) {
                ForEach(0..<bars, id: \.self) { index in
                    Capsule()
                        .fill(tint)
                        .frame(width: 3, height: height * level(index, time))
                }
            }
            .frame(height: height)
        }
        .animation(.easeOut(duration: 0.25), value: isPlaying)
        .accessibilityLabel(isPlaying ? "Sedang diputar" : "Dijeda")
    }

    private func level(_ index: Int, _ time: Double) -> CGFloat {
        guard isPlaying else { return 0.22 }
        let speed = speeds[index % speeds.count]
        let offset = offsets[index % offsets.count]
        let wave = abs(sin(time * speed + offset)) * 0.65 + abs(sin(time * speed * 0.53 + offset * 2)) * 0.35
        return 0.25 + 0.75 * wave
    }
}

struct MediaThumbnail: View {
    let media: NowPlaying
    var size: CGFloat
    private var artwork: NSImage? { AppServices.shared.nowPlaying.artwork }

    var body: some View {
        Group {
            if let artwork {
                Image(nsImage: artwork)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.22))
            } else {
                Image(nsImage: media.icon)
                    .resizable()
                    .frame(width: size, height: size)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: artwork)
    }
}

/// Isi sayap notch saat hanya media yang aktif: cover/ikon di kiri, animasi di kanan.
struct NowPlayingLiveContent: View {
    let media: NowPlaying
    let notchWidth: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            MediaThumbnail(media: media, size: 20)
                // Gambar "melompat" kecil setiap ganti lagu (tidak saat Kurangi gerakan).
                .keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? nil : media.title) { view, scale in
                    view.scaleEffect(scale)
                } keyframes: { _ in
                    SpringKeyframe(1.3, duration: 0.18)
                    SpringKeyframe(1.0, duration: 0.35)
                }
                .frame(maxWidth: .infinity)

            Spacer(minLength: notchWidth)

            MediaAnimationView(isPlaying: media.isPlaying, tint: media.tint, height: 24)
                .frame(maxWidth: .infinity)
        }
        .help([media.title, media.subtitle].compactMap { $0 }.joined(separator: " — "))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AccessibilityText.nowPlaying(app: media.appName, title: media.title,
                                                         subtitle: media.title == nil ? nil : media.subtitle,
                                                         isPlaying: media.isPlaying))
    }
}

/// Baris di notch yang terbuka: cover, judul, artis/situs, tombol kontrol (Music/Spotify),
/// dan animasi. Klik judulnya untuk membuka app pemutar.
struct NowPlayingRow: View {
    private var monitor: NowPlayingMonitor { AppServices.shared.nowPlaying }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let media = monitor.current {
            HStack(spacing: 8) {
                Button(action: monitor.activateSource) {
                    HStack(spacing: 8) {
                        MediaThumbnail(media: media, size: 22)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(media.title ?? media.appName)
                                .lineLimit(1)
                            if media.title != nil {
                                Text(media.subtitle)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Buka \(media.appName)")
                .accessibilityLabel(AccessibilityText.nowPlaying(app: media.appName, title: media.title,
                                                                 subtitle: media.title == nil ? nil : media.subtitle,
                                                                 isPlaying: media.isPlaying))
                .accessibilityHint("Buka \(media.appName)")

                if monitor.supportsControls {
                    HStack(spacing: 2) {
                        ControlButton(symbol: "backward.fill", help: String(localized: "Lagu sebelumnya")) { monitor.send(.previous) }
                        ControlButton(symbol: media.isPlaying ? "pause.fill" : "play.fill",
                                      help: media.isPlaying ? "Jeda" : "Putar") { monitor.send(.playPause) }
                        ControlButton(symbol: "forward.fill", help: String(localized: "Lagu berikutnya")) { monitor.send(.next) }
                    }
                } else {
                    MediaAnimationView(isPlaying: media.isPlaying, tint: media.tint, height: 14)
                }
            }
            .transition(.moved(edge: .top, reduced: reduceMotion))
        }
    }
}

private struct ControlButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 22, height: 22)
                .background(.white.opacity(isHovered ? 0.15 : 0), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

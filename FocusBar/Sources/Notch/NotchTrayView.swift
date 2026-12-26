//
//  NotchTrayView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import QuickLookThumbnailing

struct NotchTrayView: View {
    let model: NotchModel
    @Environment(TrayStore.self) private var tray
    @Environment(FocusTimer.self) private var timer

    var body: some View {
        HStack(spacing: 12) {
            if tray.items.isEmpty {
                emptyState
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(tray.items) { item in
                            TrayTile(item: item)
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .scrollIndicators(.never)
                .frame(maxWidth: .infinity)

                VStack(spacing: 8) {
                    Text("\(tray.items.count)")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Button {
                        withAnimation(Motion.animation()) { tray.clear() }
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 28, height: 28)
                            .background(.white.opacity(0.1), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Kosongkan tray")
                    .accessibilityLabel("Kosongkan tray, \(tray.items.count) file")
                }
                .padding(.trailing, 10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                .foregroundStyle(model.isDropTargeted ? timer.phase.tint : .white.opacity(0.15))
        }
        .background(
            model.isDropTargeted ? timer.phase.tint.opacity(0.08) : .clear,
            in: RoundedRectangle(cornerRadius: 16)
        )
        .animation(.easeOut(duration: 0.15), value: model.isDropTargeted)
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "tray.and.arrow.down")
                .font(.title2)
            Text(model.isDropTargeted ? "Lepaskan untuk menyimpan" : "Tarik file ke sini")
                .font(.callout)
        }
        .foregroundStyle(model.isDropTargeted ? AnyShapeStyle(timer.phase.tint) : AnyShapeStyle(.tertiary))
    }
}

private struct TrayTile: View {
    let item: TrayStore.Item
    @Environment(TrayStore.self) private var tray
    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 4) {
            FileThumbnail(url: item.url, size: 48)
            Text(item.url.lastPathComponent)
                .font(.caption2)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .truncationMode(.middle)
                .frame(height: 26, alignment: .top)
        }
        .frame(width: 76)
        .padding(.vertical, 6)
        .background(isHovering ? .white.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 10))
        .onHover { isHovering = $0 }
        .help(item.url.path)
        // Drag keluar ke Finder, Mail, Slack, dll.
        .onDrag {
            NSItemProvider(contentsOf: item.url) ?? NSItemProvider()
        }
        .onTapGesture(count: 2) {
            NSWorkspace.shared.open(item.url)
        }
        // Tile hanya bisa di-double-click dan diklik kanan; beri VoiceOver aksi yang sama.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.url.lastPathComponent)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { NSWorkspace.shared.open(item.url) }
        .accessibilityAction(named: "Tampilkan di Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        .accessibilityAction(named: "Hapus dari tray") { withAnimation(Motion.animation()) { tray.remove(item) } }
        .contextMenu {
            Button("Buka") { NSWorkspace.shared.open(item.url) }
            Button("Tampilkan di Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            }
            Divider()
            Button("Hapus dari tray", role: .destructive) {
                withAnimation(Motion.animation()) { tray.remove(item) }
            }
        }
    }
}

/// Preview file lewat QuickLook; kalau tidak ada, pakai ikon dari Finder.
struct FileThumbnail: View {
    let url: URL
    let size: CGFloat
    @State private var thumbnail: NSImage?

    var body: some View {
        Image(nsImage: thumbnail ?? NSWorkspace.shared.icon(forFile: url.path))
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .task(id: url) {
                thumbnail = await Self.makeThumbnail(for: url, size: size)
            }
    }

    private static func makeThumbnail(for url: URL, size: CGFloat) async -> NSImage? {
        let request = QLThumbnailGenerator.Request(
            fileAt: url,
            size: CGSize(width: size, height: size),
            scale: 2,
            representationTypes: .thumbnail
        )
        return try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
    }
}

//
//  NotchClipboardView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Tab Clipboard di notch: klik baris untuk menyalin ulang.
struct NotchClipboardView: View {
    private var history: ClipboardHistory { AppServices.shared.clipboard }
    @AppStorage(Preferences.clipboardHistoryKey) private var enabled = true

    var body: some View {
        Group {
            if !enabled {
                placeholder(symbol: "doc.on.clipboard", text: String(localized: "Riwayat clipboard dimatikan di Pengaturan"))
            } else if history.items.isEmpty {
                placeholder(symbol: "doc.on.clipboard",
                            text: String(localized: "Salin sesuatu, riwayatnya muncul di sini.\nHanya di memori, hilang saat Fonibar ditutup."))
            } else {
                HStack(alignment: .top, spacing: 8) {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(history.items) { item in
                                ClipRow(item: item, isCopied: history.justCopied == item.id)
                            }
                        }
                    }
                    .scrollIndicators(.never)

                    VStack(spacing: 8) {
                        Text("\(history.items.count)")
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        ClearAllButton(count: history.items.count) {
                            withAnimation(Motion.animation()) { history.clear() }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func placeholder(symbol: String, text: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title2)
            Text(text)
                .font(.callout)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.tertiary)
    }
}

/// Hapus semua butuh dua klik: klik pertama mengubah tombol jadi merah "Hapus semua?",
/// dan kembali normal sendiri setelah 3 detik.
private struct ClearAllButton: View {
    let count: Int
    let action: () -> Void
    @State private var armed = false
    @State private var disarm: Task<Void, Never>?

    var body: some View {
        Button {
            if armed {
                disarm?.cancel()
                armed = false
                action()
            } else {
                withAnimation(Motion.animation(.snappy)) { armed = true }
                disarm = Task {
                    try? await Task.sleep(for: .seconds(3))
                    guard !Task.isCancelled else { return }
                    withAnimation(Motion.animation(.snappy)) { armed = false }
                }
            }
        } label: {
            Image(systemName: armed ? "trash.fill" : "trash")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(armed ? .white : .primary)
                .frame(width: 28, height: 28)
                .background(armed ? AnyShapeStyle(.red) : AnyShapeStyle(.white.opacity(0.1)), in: Circle())
        }
        .buttonStyle(.plain)
        .help(armed ? "Klik lagi untuk menghapus semua \(count) item" : "Hapus semua riwayat")
        .accessibilityLabel(armed ? "Konfirmasi hapus semua \(count) item" : "Hapus semua riwayat, \(count) item")
        .onDisappear { disarm?.cancel() }
    }
}

private struct ClipRow: View {
    let item: ClipItem
    let isCopied: Bool
    @State private var isHovered = false
    private var history: ClipboardHistory { AppServices.shared.clipboard }

    var body: some View {
        // Tombol hapus sejajar dengan tombol salin, bukan di dalamnya: tombol bertumpuk
        // membuat klik × ikut memicu aksi baris.
        HStack(spacing: 4) {
            Button {
                withAnimation(Motion.animation(.snappy)) { history.copy(item) }
            } label: {
                HStack(spacing: 8) {
                    ClipKindIcon(kind: item.kind)
                        .frame(width: 18)
                    Text(item.preview)
                        .font(isCode ? .system(.callout, design: .monospaced) : .callout)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 4)
                    if isCopied {
                        Label("Disalin", systemImage: "checkmark")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.green)
                            .transition(.opacity)
                    } else if !isHovered {
                        if let icon = sourceIcon {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 14, height: 14)
                        }
                        Text(item.date, format: .relative(presentation: .numeric, unitsStyle: .narrow))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .monospacedDigit()
                    }
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isHovered && !isCopied {
                Button {
                    withAnimation(Motion.animation()) { history.remove(item) }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .frame(width: 18, height: 18)
                        .background(.white.opacity(0.12), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Hapus item ini")
                .accessibilityLabel("Hapus dari riwayat")
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(isHovered ? .white.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 7))
        .onHover { isHovered = $0 }
        .help(item.text.count > 400 ? String(item.text.prefix(400)) + "…" : item.text)
        // Tombol hapus hanya muncul saat hover; VoiceOver mendapatkannya sebagai aksi.
        .accessibilityLabel("\(item.kind.accessibilityName): \(item.preview)")
        .accessibilityValue(isCopied ? "Disalin" : "")
        .accessibilityHint("Salin lagi")
        .accessibilityAction(named: "Hapus dari riwayat") { withAnimation(Motion.animation()) { history.remove(item) } }
        .contextMenu {
            Button("Salin") { history.copy(item) }
            if case .url(let url) = item.kind {
                Button("Buka di browser") { NSWorkspace.shared.open(url) }
            }
            if case .file(let url) = item.kind {
                Button("Tampilkan di Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
            let tools = isFile ? [] : DevTransform.available(for: item.text)
            if !tools.isEmpty {
                Divider()
                Section("Ubah lalu salin") {
                    ForEach(tools) { tool in
                        Button(tool.title, systemImage: tool.symbol) {
                            if let result = tool.apply(to: item.text) { history.copyText(result) }
                        }
                    }
                }
            }
            Divider()
            Button("Hapus", role: .destructive) { history.remove(item) }
        }
    }

    private var isCode: Bool { item.kind == .code }

    private var isFile: Bool {
        if case .file = item.kind { return true }
        return false
    }

    private var sourceIcon: NSImage? {
        guard let bundleID = item.sourceBundleID,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

struct ClipKindIcon: View {
    let kind: ClipKind

    var body: some View {
        switch kind {
        case .color(let red, let green, let blue):
            Circle()
                .fill(Color(red: red, green: green, blue: blue))
                .overlay(Circle().strokeBorder(.white.opacity(0.3), lineWidth: 1))
                .frame(width: 14, height: 14)
        case .url:
            Image(systemName: "link").foregroundStyle(.cyan)
        case .code:
            Image(systemName: "chevron.left.forwardslash.chevron.right").foregroundStyle(.purple)
        case .file(let url):
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .frame(width: 16, height: 16)
        case .text:
            Image(systemName: "text.alignleft").foregroundStyle(.secondary)
        }
    }
}

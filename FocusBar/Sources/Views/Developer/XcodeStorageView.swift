//
//  XcodeStorageView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct XcodeStorageView: View {
    private var storage: XcodeStorage { AppServices.shared.xcodeStorage }

    @State private var selection: Set<String> = []
    @State private var isConfirming = false
    @State private var isRemoving = false
    @State private var result: String?

    private var selectedItems: [StorageItem] {
        storage.items.filter { selection.contains($0.id) }
    }

    var body: some View {
        List {
            Section {
                summary
                if let result {
                    Label(result, systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
            }

            ForEach(StorageItem.Category.allCases) { category in
                let items = sorted(storage.items(in: category))
                if !items.isEmpty {
                    Section {
                        ForEach(items) { item in
                            StorageRow(item: item, isSelected: binding(for: item.id))
                        }
                    } header: {
                        HStack {
                            Label(category.title, systemImage: category.symbol)
                            Spacer()
                            Text(storage.totalSize(of: items).formatted(.byteCount(style: .file)))
                                .monospacedDigit()
                        }
                    } footer: {
                        Text(category.note)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Penyimpanan Xcode")
        .toolbar {
            ToolbarItemGroup {
                Button("Pindai ulang", systemImage: "arrow.clockwise") {
                    Task { await storage.scan() }
                }
                .disabled(storage.isScanning)

                Button("Pilih yang disarankan", systemImage: "checklist") {
                    selection = storage.suggestedIDs
                }
                .disabled(storage.items.isEmpty)

                Button("Hapus", systemImage: "trash") {
                    isConfirming = true
                }
                .disabled(selection.isEmpty || isRemoving)
            }
        }
        .confirmationDialog(confirmTitle, isPresented: $isConfirming, titleVisibility: .visible) {
            Button("Bersihkan", role: .destructive, action: removeSelected)
            Button("Batal", role: .cancel) {}
        } message: {
            Text(confirmMessage)
        }
        .overlay {
            if storage.items.isEmpty && storage.isScanning {
                ProgressView("Memindai ~/Library/Developer…")
            }
        }
        .task {
            if storage.lastScan == nil { await storage.scan() }
        }
    }

    private var summary: some View {
        let total = storage.totalSize(of: storage.items)
        let suggested = storage.totalSize(of: storage.items.filter(\.isSuggested))
        let selected = storage.totalSize(of: selectedItems)
        return HStack(spacing: 12) {
            SummaryTile(title: String(localized: "Total"), value: total, tint: .primary)
            SummaryTile(title: String(localized: "Disarankan dibersihkan"), value: suggested, tint: .orange)
            SummaryTile(title: String(localized: "Dipilih"), value: selected, tint: .accentColor)
            if storage.isScanning {
                ProgressView()
                    .controlSize(.small)
                    .help("Masih menghitung ukuran…")
            }
        }
        .padding(.vertical, 4)
    }

    private var confirmTitle: String {
        String(localized: "Bersihkan \(selectedItems.count) item (\(storage.totalSize(of: selectedItems).formatted(.byteCount(style: .file))))?")
    }

    private var confirmMessage: String {
        let simulators = selectedItems.filter { $0.simulatorUDID != nil }.count
        let others = selectedItems.count - simulators
        var parts: [String] = []
        if others > 0 {
            parts.append(String(localized: "\(others) folder dipindahkan ke Trash dan masih bisa dipulihkan. Ruang baru benar-benar kosong setelah Trash dikosongkan."))
        }
        if simulators > 0 {
            parts.append(String(localized: "\(simulators) simulator dihapus permanen beserta app dan datanya."))
        }
        parts.append(String(localized: "Tutup Xcode dulu kalau project yang DerivedData-nya dihapus sedang terbuka."))
        return parts.joined(separator: "\n\n")
    }

    private func removeSelected() {
        isRemoving = true
        let ids = selection
        Task {
            let outcome = await storage.remove(ids)
            selection.subtract(ids)
            isRemoving = false
            var text = "\(outcome.freed.formatted(.byteCount(style: .file))) dibersihkan."
            if !outcome.failures.isEmpty {
                text += String(localized: " Gagal: \(outcome.failures.joined(separator: "; "))")
            }
            result = text
        }
    }

    private func sorted(_ items: [StorageItem]) -> [StorageItem] {
        items.sorted { ($0.size ?? 0) > ($1.size ?? 0) }
    }

    private func binding(for id: String) -> Binding<Bool> {
        Binding(
            get: { selection.contains(id) },
            set: { isOn in
                if isOn { selection.insert(id) } else { selection.remove(id) }
            }
        )
    }
}

private struct StorageRow: View {
    let item: StorageItem
    @Binding var isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: $isSelected)
                .toggleStyle(.checkbox)
                .labelsHidden()

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(item.name)
                        .lineLimit(1)
                    if let flag = item.flag {
                        Text(flag)
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(.orange.opacity(0.2), in: Capsule())
                            .foregroundStyle(.orange)
                    } else if item.isSuggested {
                        Text("Disarankan")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Text(item.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer()

            if let lastUsed = item.lastUsed {
                Text(lastUsed, format: .relative(presentation: .named))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .help("Terakhir dipakai \(lastUsed.formatted(date: .abbreviated, time: .shortened))")
            }

            Group {
                if let size = item.size {
                    Text(size.formatted(.byteCount(style: .file)))
                } else {
                    ProgressView().controlSize(.mini)
                }
            }
            .monospacedDigit()
            .frame(width: 80, alignment: .trailing)
        }
        .contentShape(Rectangle())
        .onTapGesture { isSelected.toggle() }
        .contextMenu {
            Button("Tampilkan di Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([item.url])
            }
        }
    }
}

private struct SummaryTile: View {
    let title: String
    let value: Int64
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value.formatted(.byteCount(style: .file)))
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

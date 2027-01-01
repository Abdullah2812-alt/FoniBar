//
//  UpdateAlertContent.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct UpdateAlertContent: View {
    let model: NotchModel
    let release: ReleaseInfo

    private var services: AppServices { .shared }
    private let tint = Color.accentColor

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Pembaruan", systemImage: "arrow.down.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                Spacer(minLength: model.notchSize.width + 24)
                Text("Terpasang \(UpdateChecker.installedVersion)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 22)
            .frame(height: model.notchSize.height)

            HStack(alignment: .center, spacing: 18) {
                Image(systemName: "sparkles")
                    .font(.system(size: 40))
                    .foregroundStyle(tint)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Fonibar \(release.version) tersedia")
                        .font(.title3.weight(.semibold))
                    Text(summary)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        button(String(localized: "Unduh"), prominent: true) { services.updates.download(release) }
                        button(String(localized: "Lewati versi ini"), prominent: false) { services.updates.skip(release) }
                        button(String(localized: "Nanti"), prominent: false) {}
                    }
                    .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 26)
            .frame(maxHeight: .infinity)
            .padding(.bottom, 12)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Fonibar \(release.version) tersedia")
    }

    /// Baris pertama catatan rilis yang berisi teks biasa.
    private var summary: String {
        let line = release.notes
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty && !$0.hasPrefix("#") }
        let plain = (line ?? String(localized: "Unduh DMG terbaru dari GitHub."))
            .replacingOccurrences(of: "**", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "-* "))
        return plain
    }

    private func button(_ title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            services.notch.dismissAlert()
        } label: {
            Text(title)
                .font(.callout.weight(prominent ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(prominent ? tint.opacity(0.85) : .white.opacity(0.12), in: Capsule())
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }
}

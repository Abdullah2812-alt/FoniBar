//
//  BuildAlertContent.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Notch turun saat build Xcode selesai ketika kamu sedang di app lain.
struct BuildAlertContent: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let model: NotchModel
    let build: BuildEvent

    private var services: AppServices { .shared }

    private var tint: Color {
        switch build.status {
        case .succeeded: .green
        case .failed: .red
        case .cancelled: .secondary
        }
    }

    private var headline: String {
        switch build.status {
        case .succeeded: build.warnings > 0 ? "Build berhasil · \(build.warnings) warning" : "Build berhasil"
        case .failed: String(localized: "Build gagal · \(build.errors) error")
        case .cancelled: "Build dibatalkan"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Xcode", systemImage: "hammer.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                Spacer(minLength: model.notchSize.width + 24)
                Text("Hari ini \(services.todayBuildSeconds().buildDuration)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .help("Total waktu build hari ini")
            }
            .padding(.horizontal, 22)
            .frame(height: model.notchSize.height)

            HStack(alignment: .center, spacing: 18) {
                Image(systemName: build.status.symbol)
                    .font(.system(size: 46))
                    .foregroundStyle(tint)
                    .symbolEffect(.bounce, value: reduceMotion ? nil : build.id)

                VStack(alignment: .leading, spacing: 6) {
                    Text(headline)
                        .font(.title3.weight(.semibold))
                    Text("\(build.scheme) · \(build.project) · \(build.duration.buildDuration)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    HStack(spacing: 8) {
                        button(build.status == .failed ? "Lihat error" : String(localized: "Kembali ke Xcode"), prominent: true) {
                            services.activateXcode()
                        }
                        button(String(localized: "Tutup"), prominent: false) {}
                    }
                    .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 26)
            .frame(maxHeight: .infinity)
            .padding(.bottom, 12)
        }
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

//
//  WelcomeBackContent.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Notch menyapa saat kamu kembali setelah timer dijeda otomatis.
struct WelcomeBackContent: View {
    let model: NotchModel
    let away: TimeInterval
    @Environment(FocusTimer.self) private var timer

    private var services: AppServices { .shared }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Dijeda otomatis", systemImage: "pause.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(timer.phase.tint)
                Spacer(minLength: model.notchSize.width + 24)
                Text(timer.formattedRemaining)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 22)
            .frame(height: model.notchSize.height)

            HStack(alignment: .center, spacing: 18) {
                Text("👋")
                    .font(.system(size: 52))

                VStack(alignment: .leading, spacing: 6) {
                    Text("Selamat datang kembali")
                        .font(.title3.weight(.semibold))
                    Text("Kamu pergi \(away.shortDuration). Timer dijeda di \(timer.formattedRemaining).")
                        .font(.callout)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        button(String(localized: "Lanjutkan"), prominent: true) {
                            timer.start()
                        }
                        button(String(localized: "Hitung \(away.shortDuration) itu"), prominent: false) {
                            timer.consume(away)
                            if timer.state == .paused { timer.start() }
                        }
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
    }

    private func button(_ title: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            services.notch.dismissAlert()
        } label: {
            Text(title)
                .font(.callout.weight(prominent ? .semibold : .regular))
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(prominent ? AnyShapeStyle(timer.phase.tint) : AnyShapeStyle(.white.opacity(0.12)), in: Capsule())
                .foregroundStyle(prominent ? .black : .primary)
        }
        .buttonStyle(.plain)
    }
}

//
//  DistractionAlertContent.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct DistractionAlertContent: View {
    let model: NotchModel
    let alert: DistractionAlert
    @Environment(FocusTimer.self) private var timer

    private var services: AppServices { .shared }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label(alert.site == nil ? "App pengalih" : "Situs pengalih",
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
                Spacer(minLength: model.notchSize.width + 24)
                Text(timer.formattedRemaining)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(timer.phase.tint)
            }
            .padding(.horizontal, 22)
            .frame(height: model.notchSize.height)

            HStack(alignment: .center, spacing: 18) {
                Image(nsImage: AppLookup.icon(for: alert.bundleID))
                    .resizable()
                    .frame(width: 64, height: 64)
                    .overlay(alignment: .bottomTrailing) {
                        if alert.site != nil {
                            Image(systemName: "globe")
                                .font(.system(size: 14, weight: .bold))
                                .padding(4)
                                .background(.orange, in: Circle())
                                .foregroundStyle(.black)
                        }
                    }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Lagi fokus, nih.")
                        .font(.title3.weight(.semibold))
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Button {
                            services.distractionGuard.dismissSource(of: alert)
                            services.notch.dismissAlert()
                        } label: {
                            Text(alert.site == nil ? "Sembunyikan \(alert.appName)" : "Tutup tab")
                                .font(.callout.weight(.semibold))
                                .padding(.horizontal, 12)
                                .frame(height: 28)
                                .background(timer.phase.tint, in: Capsule())
                                .foregroundStyle(.black)
                        }
                        .buttonStyle(.plain)

                        Button {
                            services.distractionGuard.snooze(alert)
                            services.notch.dismissAlert()
                        } label: {
                            Text("Izinkan 5 menit")
                                .font(.callout)
                                .padding(.horizontal, 12)
                                .frame(height: 28)
                                .background(.white.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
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

    private var message: String {
        var text = String(localized: "\(alert.site ?? alert.appName) ada di daftar pengalih")
        if let task = timer.focusTask {
            text += String(localized: ", padahal kamu sedang mengerjakan \"\(task.title)\"")
        }
        return text + "."
    }
}

//
//  MeetingAlertContent.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Notch turun beberapa menit sebelum meeting dimulai.
struct MeetingAlertContent: View {
    let model: NotchModel
    let meeting: MeetingInfo
    @Environment(FocusTimer.self) private var timer

    private var services: AppServices { .shared }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Meeting sebentar lagi", systemImage: "calendar")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(meeting.color)
                Spacer(minLength: model.notchSize.width + 24)
                Text(meeting.start, format: .dateTime.hour().minute())
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 22)
            .frame(height: model.notchSize.height)

            HStack(alignment: .center, spacing: 16) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(meeting.color)
                    .frame(width: 6, height: 72)

                VStack(alignment: .leading, spacing: 6) {
                    Text(meeting.title)
                        .font(.title3.weight(.semibold))
                        .lineLimit(1)
                    TimelineView(.periodic(from: .now, by: 15)) { _ in
                        Text(subtitle)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 8) {
                        if let url = meeting.joinURL {
                            alertButton(String(localized: "Gabung"), systemImage: "video.fill", prominent: true) {
                                if timer.state == .running { timer.pause() }
                                NSWorkspace.shared.open(url)
                                services.notch.dismissAlert()
                            }
                        } else if timer.state == .running {
                            alertButton(String(localized: "Jeda fokus"), systemImage: "pause.fill", prominent: true) {
                                timer.pause()
                                services.notch.dismissAlert()
                            }
                        }
                        alertButton(String(localized: "Tutup"), systemImage: nil, prominent: false) {
                            services.notch.dismissAlert()
                        }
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

    private var subtitle: String {
        let start = meeting.start.formatted(date: .omitted, time: .shortened)
        var text = String(localized: "Mulai \(start) · \(meeting.relativeText)")
        if timer.state == .running && timer.phase == .focus {
            text += String(localized: " · fokus sisa \(timer.formattedRemaining)")
        }
        return text
    }

    private func alertButton(_ title: String, systemImage: String?, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title)
            }
            .font(.callout.weight(prominent ? .semibold : .regular))
            .padding(.horizontal, 12)
            .frame(height: 28)
            .background(prominent ? AnyShapeStyle(meeting.color) : AnyShapeStyle(.white.opacity(0.12)), in: Capsule())
            .foregroundStyle(prominent ? .black : .primary)
        }
        .buttonStyle(.plain)
    }
}

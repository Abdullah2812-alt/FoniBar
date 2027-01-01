//
//  MeetingRow.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Membaca `CalendarService` langsung; Observation tetap melacaknya walau tidak lewat environment.
struct NextMeetingRow: View {
    private var calendar: CalendarService { AppServices.shared.calendar }

    var body: some View {
        if let meeting = calendar.highlighted {
            TimelineView(.periodic(from: .now, by: 30)) { _ in
                HStack(spacing: 8) {
                    Capsule()
                        .fill(meeting.color)
                        .frame(width: 3, height: 14)
                    Text(meeting.title)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(meeting.isOngoing ? String(localized: "sekarang") : meeting.start.formatted(date: .omitted, time: .shortened))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    if let url = meeting.joinURL, meeting.isOngoing || meeting.start.timeIntervalSinceNow < 15 * 60 {
                        Button {
                            NSWorkspace.shared.open(url)
                        } label: {
                            Image(systemName: "video.fill")
                                .foregroundStyle(meeting.color)
                        }
                        .buttonStyle(.plain)
                        .help("Gabung meeting")
                    }
                }
                .help("\(meeting.title) · \(meeting.relativeText)")
            }
        }
    }
}

/// Ikon kecil di samping timer saat durasi sesi dipendekkan karena meeting.
struct FittedToMeetingIndicator: View {
    @Environment(FocusTimer.self) private var timer

    var body: some View {
        if timer.fittedToMeeting {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
                .help("Durasi dipendekkan agar selesai sebelum meeting berikutnya")
        }
    }
}

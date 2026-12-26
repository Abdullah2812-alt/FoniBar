//
//  FocusTaskBadge.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct FocusTaskBadge: View {
    @Environment(FocusTimer.self) private var timer

    var body: some View {
        if let task = timer.focusTask {
            HStack(spacing: 4) {
                Image(systemName: "scope")
                    .foregroundStyle(timer.phase.tint)
                    .accessibilityHidden(true)
                Text(task.title)
                    .accessibilityLabel("Mengerjakan: \(task.title)")
                    .lineLimit(1)
                    .truncationMode(.tail)
                Button {
                    timer.focusTask = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .help("Lepas tugas")
                .accessibilityLabel("Lepas tugas")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

struct FocusOnTaskButton: View {
    let task: TaskItem
    @Environment(FocusTimer.self) private var timer

    private var isCurrent: Bool { timer.focusTask === task }

    var body: some View {
        Button {
            timer.focus(on: task)
        } label: {
            Image(systemName: isCurrent ? "scope" : "play.circle.fill")
                .foregroundStyle(isCurrent ? AnyShapeStyle(timer.phase.tint) : AnyShapeStyle(.secondary))
        }
        .buttonStyle(.plain)
        .help(isCurrent ? "Sedang dikerjakan" : "Fokus pada tugas ini")
        .accessibilityLabel(isCurrent ? "Sedang dikerjakan: \(task.title)" : "Fokus pada \(task.title)")
    }
}

extension TimeInterval {
    /// 2700 → "45m", 5400 → "1j 30m"
    var shortDuration: String {
        let minutes = Int(self / 60)
        if minutes == 0 { return "<1m" }
        return minutes >= 60 ? "\(minutes / 60)j \(minutes % 60)m" : "\(minutes)m"
    }
}

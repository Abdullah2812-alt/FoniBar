//
//  MenuContentView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData

struct MenuContentView: View {
    @Environment(FocusTimer.self) private var timer
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings
    @Environment(\.modelContext) private var context
    @AppStorage(Preferences.dailyGoalMinutesKey) private var dailyGoal = 120

    @Query(sort: \FocusSession.startedAt, order: .reverse) private var sessions: [FocusSession]
    @Query(filter: #Predicate<TaskItem> { !$0.isDone }, sort: \TaskItem.createdAt)
    private var openTasks: [TaskItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            timerSection
            Divider()
            NextMeetingRow()
                .font(.callout)
            todaySummary
            if !openTasks.isEmpty {
                taskList
            }
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 300)
    }

    private var timerSection: some View {
        VStack(spacing: 10) {
            Label(timer.phase.title, systemImage: timer.phase.symbol)
                .font(.headline)
                .foregroundStyle(timer.phase == .focus ? Color.accentColor : .green)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(timer.formattedRemaining)
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                FittedToMeetingIndicator()
            }

            FocusTaskBadge()

            ProgressView(value: timer.progress)
                .tint(timer.phase == .focus ? Color.accentColor : .green)

            HStack {
                Button(action: timer.reset) {
                    Image(systemName: "arrow.counterclockwise")
                }
                .help("Reset")
                .disabled(timer.state == .idle)

                Button(action: timer.toggle) {
                    Label(timer.state == .running ? "Jeda" : "Mulai",
                          systemImage: timer.state == .running ? "pause.fill" : "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.space, modifiers: [])

                Button(action: timer.skip) {
                    Image(systemName: "forward.end.fill")
                }
                .help("Lewati ke fase berikutnya")
            }
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity)
    }

    private var todaySummary: some View {
        let today = sessions.filter { Calendar.current.isDateInToday($0.startedAt) }
        let minutes = Int(today.reduce(0) { $0 + $1.duration } / 60)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Hari ini")
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(today.count) sesi · \(minutes)/\(dailyGoal) menit")
                    .monospacedDigit()
            }
            ProgressView(value: min(1, Double(minutes) / Double(max(dailyGoal, 1))))
                .tint(minutes >= dailyGoal ? .green : .orange)
        }
        .font(.callout)
    }

    private var taskList: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Tugas")
                .font(.caption)
                .foregroundStyle(.secondary)
            ForEach(openTasks.prefix(5)) { task in
                Toggle(isOn: Binding(
                    get: { task.isDone },
                    set: { done in
                        if done { timer.release(task) }
                        task.setDone(done)
                        try? context.save()
                    }
                )) {
                    HStack {
                        Text(task.title).lineLimit(1)
                        Spacer(minLength: 4)
                        FocusOnTaskButton(task: task)
                    }
                }
                .toggleStyle(.checkbox)
            }
            if openTasks.count > 5 {
                Text("+\(openTasks.count - 5) lainnya")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var footer: some View {
        HStack {
            Button {
                AppServices.shared.quickCapture.show()
            } label: {
                Label("Catat", systemImage: "plus")
            }
            .help("Quick Capture (\(Preferences.hotKey.display))")

            Spacer()

            Button {
                openWindow(id: WindowID.dashboard)
                NSApp.activate()
            } label: {
                Image(systemName: "chart.bar.xaxis")
            }
            .help("Statistik & tugas")

            Button {
                openSettings()
                NSApp.activate()
            } label: {
                Image(systemName: "gearshape")
            }
            .help("Pengaturan")

            Button {
                NSApp.terminate(nil)
            } label: {
                Image(systemName: "power")
            }
            .help("Keluar")
        }
        .buttonStyle(.borderless)
    }
}

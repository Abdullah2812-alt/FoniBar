//
//  TasksView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData

struct TasksView: View {
    @Environment(\.modelContext) private var context
    @Environment(FocusTimer.self) private var timer
    @Query(sort: \TaskItem.createdAt, order: .reverse) private var tasks: [TaskItem]
    @State private var newTitle = ""

    private var openTasks: [TaskItem] { tasks.filter { !$0.isDone } }
    private var doneTasks: [TaskItem] { tasks.filter(\.isDone) }

    var body: some View {
        List {
            Section {
                TextField("Tugas baru…", text: $newTitle)
                    .textFieldStyle(.plain)
                    .onSubmit(add)
            }
            Section("Belum selesai (\(openTasks.count))") {
                ForEach(openTasks) { row(for: $0) }
            }
            if !doneTasks.isEmpty {
                Section("Selesai (\(doneTasks.count))") {
                    ForEach(doneTasks) { row(for: $0) }
                }
            }
        }
        .navigationTitle("Tugas")
        .toolbar {
            if !doneTasks.isEmpty {
                Button("Hapus yang selesai", systemImage: "trash", action: clearDone)
            }
        }
    }

    private func row(for task: TaskItem) -> some View {
        Toggle(isOn: Binding(
            get: { task.isDone },
            set: { done in
                if done { timer.release(task) }
                task.setDone(done)
                try? context.save()
            }
        )) {
            HStack {
                Text(task.title)
                    .strikethrough(task.isDone)
                    .foregroundStyle(task.isDone ? .secondary : .primary)
                Spacer()
                if task.focusSeconds > 0 {
                    Label(task.focusSeconds.shortDuration, systemImage: "timer")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                if !task.isDone {
                    FocusOnTaskButton(task: task)
                }
            }
        }
        .toggleStyle(.checkbox)
        .contextMenu {
            if !task.isDone {
                Button("Fokus pada tugas ini") { timer.focus(on: task) }
                Divider()
            }
            Button("Hapus", role: .destructive) {
                timer.release(task)
                context.delete(task)
                try? context.save()
            }
        }
    }

    private func add() {
        let title = newTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        context.insert(TaskItem(title: title))
        try? context.save()
        newTitle = ""
    }

    private func clearDone() {
        for task in doneTasks {
            timer.release(task)
            context.delete(task)
        }
        try? context.save()
    }
}

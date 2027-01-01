//
//  QuickCaptureView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData

struct QuickCaptureView: View {
    let onClose: () -> Void
    /// Panel menyesuaikan tingginya dengan isi (saran perintah membuatnya memanjang).
    let onHeightChange: (CGFloat) -> Void

    private enum Feedback: Equatable {
        case running
        case success(String)
        case failure(String)
    }

    @Environment(FocusTimer.self) private var timer
    @Environment(\.modelContext) private var context
    @State private var text = ""
    @State private var highlighted = 0
    @State private var feedback: Feedback?
    @FocusState private var focused: Bool

    private var command: Command { Command(text) }
    private var suggestions: [CommandSuggestion] { CommandSuggestion.matching(text) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: command.symbol)
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .frame(width: 28)
                    .contentTransition(.symbolEffect(.replace))
                TextField("Tambah tugas, \"fokus 25\", \"sim dark\"…", text: $text)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22))
                    .focused($focused)
                    .onSubmit(submit)
                    .onKeyPress(.downArrow) { move(1) }
                    .onKeyPress(.upArrow) { move(-1) }
                    .onKeyPress(.tab) { complete() }
                    .disabled(feedback == .running)
            }

            status
                .font(.caption)
                .padding(.leading, 40)

            if !suggestions.isEmpty && feedback == nil {
                Divider()
                VStack(spacing: 2) {
                    ForEach(Array(suggestions.enumerated()), id: \.element.id) { index, suggestion in
                        SuggestionRow(suggestion: suggestion, isHighlighted: index == highlighted)
                            .onTapGesture {
                                highlighted = index
                                _ = complete()
                            }
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(width: 560, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { onHeightChange($0) }
        .onExitCommand(perform: onClose)
        .onAppear { focused = true }
        .onChange(of: text) {
            highlighted = 0
            if case .failure = feedback { feedback = nil }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch feedback {
        case .running:
            HStack(spacing: 6) {
                ProgressView().controlSize(.mini)
                Text("Menjalankan…").foregroundStyle(.secondary)
            }
        case .success(let message):
            Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .failure(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        case nil:
            Text(suggestions.isEmpty ? command.hint : String(localized: "↑↓ pilih · Tab lengkapi · \(command.hint)"))
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Keyboard

    private func move(_ delta: Int) -> KeyPress.Result {
        guard !suggestions.isEmpty else { return .ignored }
        highlighted = (highlighted + delta + suggestions.count) % suggestions.count
        return .handled
    }

    /// Tab: isi field dengan saran yang dipilih.
    private func complete() -> KeyPress.Result {
        guard suggestions.indices.contains(highlighted) else { return .ignored }
        text = suggestions[highlighted].template
        return .handled
    }

    // MARK: - Aksi

    private func submit() {
        switch command {
        case .empty, .incomplete:
            return
        case .focus(let minutes):
            timer.startFocus(minutes: minutes)
            onClose()
        case .task(let title):
            context.insert(TaskItem(title: title))
            try? context.save()
            onClose()
        case .dashboard(let section):
            onClose()
            AppServices.shared.openDashboard(section)
        case .simulator(let sim):
            run(sim)
        case .uuid:
            let uuid = UUID().uuidString
            AppServices.shared.clipboard.copyText(uuid)
            feedback = .success(String(localized: "Disalin: \(uuid)"))
            Task {
                try? await Task.sleep(for: .seconds(1.2))
                onClose()
            }
        case .port(let number):
            NSWorkspace.shared.open(URL(string: "http://localhost:\(number)")!)
            onClose()
        case .snippet(let query, let run):
            let library = AppServices.shared.snippets
            guard let snippet = SnippetExpander.match(query, in: library.snippets).first else { return }
            if let problem = run ? library.run(snippet) : library.copy(snippet) {
                feedback = .failure(problem)
                return
            }
            if run {
                onClose()
            } else {
                feedback = .success(String(localized: "Disalin: \(snippet.name)"))
                Task {
                    try? await Task.sleep(for: .seconds(1))
                    onClose()
                }
            }
        case .project(let query):
            let library = AppServices.shared.projects
            guard let project = ProjectScanner.match(query, in: library.ordered).first else { return }
            library.open(project)
            onClose()
        case .awake(let action):
            AppServices.shared.perform(action)
            feedback = .success(action == .off ? String(localized: "Mac boleh tidur lagi") : "Mac tetap menyala \(AppServices.shared.keepAwake.statusText())")
            Task {
                try? await Task.sleep(for: .seconds(1))
                onClose()
            }
        case .branchTask:
            guard let title = Command.branchTaskTitle else { return }
            context.insert(TaskItem(title: title))
            try? context.save()
            onClose()
        }
    }

    /// Perintah simulator butuh beberapa detik; panel tetap terbuka untuk menampilkan hasilnya.
    private func run(_ sim: SimCommand) {
        feedback = .running
        Task {
            do {
                let message = try await AppServices.shared.simulators.perform(sim)
                feedback = .success(message)
                try? await Task.sleep(for: .seconds(1.2))
                onClose()
            } catch {
                feedback = .failure(error.localizedDescription)
                focused = true
            }
        }
    }
}

private struct SuggestionRow: View {
    let suggestion: CommandSuggestion
    let isHighlighted: Bool

    var body: some View {
        HStack {
            Text(suggestion.template)
                .font(.system(.body, design: .monospaced))
            Spacer()
            Text(suggestion.detail)
                .foregroundStyle(.secondary)
        }
        .font(.callout)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(isHighlighted ? Color.accentColor.opacity(0.25) : .clear, in: RoundedRectangle(cornerRadius: 6))
        .contentShape(Rectangle())
        .padding(.leading, 30)
    }
}

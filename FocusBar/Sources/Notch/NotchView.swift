//
//  NotchView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData

struct NotchView: View {
    let model: NotchModel
    @Environment(FocusTimer.self) private var timer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var media: NowPlaying? { AppServices.shared.nowPlaying.current }
    private var isLive: Bool { timer.state != .idle || media != nil }
    private var isFlashing: Bool { !model.isExpanded && model.flash != nil }
    private var topRadius: CGFloat { model.isExpanded ? 14 : isFlashing ? 10 : 6 }
    private var bottomRadius: CGFloat { model.isExpanded ? 26 : isFlashing ? 20 : 12 }

    /// Ukuran badan notch (tanpa lengkungan atas).
    private var bodySize: CGSize {
        if model.isExpanded { return NotchModel.expandedSize }
        return isFlashing ? model.flashSize() : model.collapsedSize(isLive: isLive)
    }

    var body: some View {
        ZStack(alignment: .top) {
            NotchShape(topRadius: topRadius, bottomRadius: bottomRadius)
                .fill(.black)
                .frame(width: bodySize.width + topRadius * 2, height: bodySize.height)
                .shadow(color: .black.opacity(model.isExpanded ? 0.35 : 0), radius: 14, y: 8)

            content
                .frame(width: bodySize.width, height: bodySize.height)
                .clipShape(NotchShape(topRadius: 0, bottomRadius: bottomRadius))
        }
        .frame(width: NotchModel.windowSize.width, height: NotchModel.windowSize.height, alignment: .top)
        .environment(\.colorScheme, .dark)
        .animation(Motion.animation(.spring(response: 0.38, dampingFraction: 0.78), reduced: reduceMotion), value: model.isExpanded)
        .animation(Motion.animation(.spring(response: 0.4, dampingFraction: 0.85), reduced: reduceMotion), value: isLive)
        .animation(Motion.animation(.spring(response: 0.45, dampingFraction: 0.72), reduced: reduceMotion), value: model.flash)
        .animation(Motion.animation(.spring(response: 0.4, dampingFraction: 0.85), reduced: reduceMotion), value: media?.bundleID)
    }

    @ViewBuilder
    private var content: some View {
        if model.isExpanded, let alert = model.alert {
            Group {
                switch alert {
                case .distraction(let distraction):
                    DistractionAlertContent(model: model, alert: distraction)
                case .meeting(let meeting):
                    MeetingAlertContent(model: model, meeting: meeting)
                case .welcomeBack(let away):
                    WelcomeBackContent(model: model, away: away)
                case .build(let build):
                    BuildAlertContent(model: model, build: build)
                case .prayer(let prayer):
                    PrayerAlertContent(model: model, alert: prayer)
                case .update(let release):
                    UpdateAlertContent(model: model, release: release)
                }
            }
            .transition(.scaled(0.92, anchor: .top, reduced: reduceMotion))
        } else if model.isExpanded {
            ExpandedNotchContent(model: model)
                .transition(.scaled(0.92, anchor: .top, reduced: reduceMotion))
        } else if let flash = model.flash {
            ChargingFlashContent(state: AppServices.shared.power.state, isLowWarning: flash == .lowBattery,
                                 notchWidth: model.notchSize.width, notchHeight: model.notchSize.height)
                .id(flash)
                .transition(.opacity)
        } else if timer.state != .idle {
            LiveNotchContent(notchWidth: model.notchSize.width, media: media)
                .transition(.opacity)
                .modifier(CollapsedAccessibility())
        } else if let media {
            NowPlayingLiveContent(media: media, notchWidth: model.notchSize.width)
                .transition(.opacity)
                .modifier(CollapsedAccessibility())
        }
    }
}

/// Notch tertutup hanya terbuka lewat hover; pengguna VoiceOver butuh aksi.
private struct CollapsedAccessibility: ViewModifier {
    func body(content: Content) -> some View {
        content
            .accessibilityAddTraits(.updatesFrequently)
            .accessibilityHint("Buka panel Fonibar")
            .accessibilityAction { AppServices.shared.notch.setExpandedForAccessibility(true) }
            .accessibilityAction(named: "Buka panel") { AppServices.shared.notch.setExpandedForAccessibility(true) }
    }
}

/// Collapsed saat timer jalan: ikon + progress di kiri notch, sisa waktu di kanan.
private struct LiveNotchContent: View {
    let notchWidth: CGFloat
    /// Media yang diputar bersamaan dengan timer: equalizer kecil di samping cincin.
    let media: NowPlaying?
    @Environment(FocusTimer.self) private var timer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.15), lineWidth: 2)
                Circle()
                    .trim(from: 0, to: timer.progress)
                    .stroke(timer.phase.tint, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: timer.state == .paused ? "pause.fill" : timer.phase.symbol)
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(timer.phase.tint)
            }
            .frame(width: 18, height: 18)
                if let media {
                    MediaAnimationView(isPlaying: media.isPlaying, tint: media.tint, height: 14)
                        .transition(.scaled(0.5, reduced: reduceMotion))
                }
            }
            .frame(maxWidth: .infinity)

            Spacer(minLength: notchWidth)

            Text(timer.formattedRemaining)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(timer.state == .paused ? .secondary : .primary)
                .numericTransition(reduced: reduceMotion)
                .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var label: String {
        var text = timer.accessibilityDescription
        if let media {
            text += ". " + AccessibilityText.nowPlaying(app: media.appName, title: media.title,
                                                       subtitle: media.title == nil ? nil : media.subtitle, isPlaying: media.isPlaying)
        }
        return text
    }
}

private struct ExpandedNotchContent: View {
    let model: NotchModel
    @Environment(FocusTimer.self) private var timer
    @Environment(TrayStore.self) private var tray
    /// Kapsul timer diklik: tampilkan kartu timer walau ada hal lain. Ikut
    /// ter-reset setiap notch ditutup, karena view ini dibuat ulang.
    @State private var pinnedTimer = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var card: SmartCardKind { SmartCardChooser.current(pinnedTimer: pinnedTimer) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                NotchTabButton(title: String(localized: "Hari ini"), symbol: "sun.max",
                               isSelected: model.tab == .focus) { model.tab = .focus }
                NotchTabButton(title: tray.items.isEmpty ? "Tray" : "Tray \(tray.items.count)",
                               symbol: "tray.full",
                               isSelected: model.tab == .tray) { model.tab = .tray }
                NotchTabButton(title: "Clipboard", symbol: "doc.on.clipboard",
                               isSelected: model.tab == .clipboard) { model.tab = .clipboard }
                Spacer(minLength: model.notchSize.width + 24)
                if AppServices.shared.focusFilter.isActive {
                    Image(systemName: "moon.fill")
                        .font(.caption)
                        .foregroundStyle(.indigo)
                        .help("Focus macOS aktif: \(AppServices.shared.focusFilter.config.summary)")
                        .accessibilityLabel("Focus macOS aktif")
                        .accessibilityValue(AppServices.shared.focusFilter.config.summary)
                        .padding(.trailing, 4)
                }
                TimerPill(pinned: Binding(
                    get: { pinnedTimer },
                    set: { pinnedTimer = $0; if $0 { model.tab = .focus } }
                ))
                KeepAwakeIndicator()
                NotchHeaderButton(symbol: "rectangle.grid.2x2", help: String(localized: "Buka Dashboard")) {
                    AppServices.shared.openDashboard()
                }
                .padding(.leading, 2)
                NotchHeaderButton(symbol: "gearshape", help: String(localized: "Pengaturan")) {
                    AppServices.shared.openSettings()
                }
            }
            .padding(.horizontal, 18)
            .frame(height: model.notchSize.height)

            Group {
                switch model.tab {
                case .focus:
                    HStack(alignment: .top, spacing: 14) {
                        SmartCardView(kind: card)
                            .frame(width: 228)
                        NotchTasksColumn(model: model, card: card)
                    }
                    .animation(Motion.animation(.spring(response: 0.35, dampingFraction: 0.85), reduced: reduceMotion), value: card)
                case .tray:
                    NotchTrayView(model: model)
                case .clipboard:
                    NotchClipboardView()
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
        // File bisa di-drop di mana saja di panel; otomatis pindah ke tab Tray.
        .dropDestination(for: URL.self) { urls, _ in
            withAnimation(Motion.animation()) { tray.add(urls) }
            model.tab = .tray
            return true
        } isTargeted: { targeted in
            model.isDropTargeted = targeted
            if targeted { model.tab = .tray }
        }
        .animation(.easeInOut(duration: 0.18), value: model.tab)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Panel Fonibar")
        .accessibilityAction(.escape) { AppServices.shared.notch.setExpandedForAccessibility(false) }
        .accessibilityAction(named: "Tutup panel") { AppServices.shared.notch.setExpandedForAccessibility(false) }
    }
}

private struct NotchTabButton: View {
    let title: String
    let symbol: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        // Ruang di kiri notch sempit: hanya tab aktif yang menampilkan nama.
        Button(action: action) {
            Group {
                if isSelected {
                    Label(title, systemImage: symbol).labelStyle(.titleAndIcon)
                } else {
                    Image(systemName: symbol)
                }
            }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(isSelected ? .white.opacity(0.14) : .clear, in: Capsule())
                .foregroundStyle(isSelected ? .primary : .secondary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

private struct NotchTasksColumn: View {
    let model: NotchModel
    /// Info yang sudah tampil sebagai kartu tidak diulang di sini.
    let card: SmartCardKind
    @Environment(FocusTimer.self) private var timer
    @Environment(\.modelContext) private var context
    @Query(filter: #Predicate<TaskItem> { !$0.isDone }, sort: \TaskItem.createdAt)
    private var openTasks: [TaskItem]

    @State private var text = ""
    @FocusState private var focused: Bool

    private var showsMeetingRow: Bool { card != .meeting }
    private var showsMediaRow: Bool { card != .media }

    /// Setiap baris info (meeting, repo) mengurangi satu tugas agar tetap muat.
    private var visibleTaskCount: Int {
        let services = AppServices.shared
        let infoRows = (showsMeetingRow && services.calendar.highlighted != nil ? 1 : 0)
            + (services.git.status == nil ? 0 : 1)
            + (showsMediaRow && services.nowPlaying.current != nil ? 1 : 0)
        return max(1, 3 - infoRows)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Tugas")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if openTasks.count > visibleTaskCount {
                    Text("+\(openTasks.count - visibleTaskCount) lainnya")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }

            if showsMeetingRow {
                NextMeetingRow()
                    .font(.callout)
            }
            RepoRow()
                .font(.callout)
            if showsMediaRow {
                NowPlayingRow()
                    .font(.callout)
            }

            if openTasks.isEmpty {
                Text("Belum ada tugas.")
                    .font(.callout)
                    .foregroundStyle(.tertiary)
            }
            ForEach(openTasks.prefix(visibleTaskCount)) { task in
                NotchTaskRow(task: task)
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Image(systemName: Command(text).symbol)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Tambah tugas atau \"fokus 25\"", text: $text)
                    .textFieldStyle(.plain)
                    .accessibilityLabel("Tambah tugas atau perintah")
                    .accessibilityHint(Command(text).hint)
                    .focused($focused)
                    .onSubmit(submit)
            }
            .font(.callout)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        }
        .onChange(of: focused) { _, isFocused in
            model.isEditing = isFocused
        }
        .onChange(of: model.isEditing) { _, editing in
            if !editing { focused = false }
        }
    }

    private func submit() {
        switch Command(text) {
        case .empty, .incomplete:
            return
        case .focus(let minutes):
            timer.startFocus(minutes: minutes)
        case .task(let title):
            context.insert(TaskItem(title: title))
            try? context.save()
        case .dashboard(let section):
            AppServices.shared.openDashboard(section)
        case .simulator(let sim):
            Task { _ = try? await AppServices.shared.simulators.perform(sim) }
        case .awake(let action):
            AppServices.shared.perform(action)
        case .port(let number):
            NSWorkspace.shared.open(URL(string: "http://localhost:\(number)")!)
        case .snippet(let query, let run):
            let library = AppServices.shared.snippets
            library.load()
            if let snippet = SnippetExpander.match(query, in: library.snippets).first {
                if run { library.run(snippet) } else { library.copy(snippet) }
            }
        case .uuid:
            AppServices.shared.clipboard.copyText(UUID().uuidString)
        case .project(let query):
            let library = AppServices.shared.projects
            if let project = ProjectScanner.match(query, in: library.ordered).first { library.open(project) }
        case .branchTask:
            guard let title = Command.branchTaskTitle else { return }
            context.insert(TaskItem(title: title))
            try? context.save()
        }
        text = ""
    }
}

private struct NotchTaskRow: View {
    let task: TaskItem
    @Environment(\.modelContext) private var context
    @Environment(FocusTimer.self) private var timer
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 8) {
            Button {
                timer.release(task)
                withAnimation(Motion.animation()) { task.setDone(true) }
                try? context.save()
            } label: {
                Image(systemName: isHovering ? "checkmark.circle" : "circle")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("Tandai selesai")
            .accessibilityLabel("Tandai selesai: \(task.title)")

            Text(task.title)
                .lineLimit(1)
            Spacer(minLength: 0)
            if task.focusSeconds > 0 {
                Text(task.focusSeconds.shortDuration)
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(.tertiary)
                    .accessibilityLabel("Sudah difokuskan \(AccessibilityText.duration(Int(task.focusSeconds)))")
            }
            FocusOnTaskButton(task: task)
                .opacity(isHovering ? 1 : 0.0001)
        }
        .font(.callout)
        .contentShape(Rectangle())
        .onHover { isHovering = $0 }
    }
}

extension TimerPhase {
    var tint: Color { self == .focus ? .orange : .mint }
}

/// ☕ di header selama Mac dijaga tetap menyala; klik untuk mematikan.
private struct KeepAwakeIndicator: View {
    private var keepAwake: KeepAwake { AppServices.shared.keepAwake }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if keepAwake.isActive {
            Button {
                withAnimation(Motion.animation()) { keepAwake.stop() }
            } label: {
                Image(systemName: "cup.and.saucer.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.brown)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Mac tetap menyala \(keepAwake.statusText()) · klik untuk mematikan")
            .accessibilityLabel("Mac tetap menyala \(keepAwake.statusText())")
            .accessibilityHint("Matikan")
            .transition(.scaled(0.5, reduced: reduceMotion))
        }
    }
}

private struct NotchHeaderButton: View {
    let symbol: String
    let help: String
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(isHovering ? .primary : .secondary)
                .frame(width: 24, height: 22)
                .background(.white.opacity(isHovering ? 0.12 : 0), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

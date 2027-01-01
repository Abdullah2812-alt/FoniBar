//
//  FocusBarWidget.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import WidgetKit

@main
struct FocusBarWidgetBundle: WidgetBundle {
    var body: some Widget {
        FocusBarWidget()
    }
}

struct FocusBarWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FocusBarWidget", provider: Provider()) { entry in
            FocusBarWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    LinearGradient(colors: [Color(white: 0.13), Color(white: 0.07)], startPoint: .top, endPoint: .bottom)
                }
        }
        .configurationDisplayName("Fonibar")
        .description("Timer fokus, target harian, dan tugas berikutnya.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Timeline

struct Entry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
    /// Entri kedua yang dijadwalkan tepat saat sesi habis.
    var finished = false
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(date: .now, snapshot: context.isPreview ? .placeholder : (WidgetSnapshot.load() ?? .placeholder)))
    }

    /// App yang memanggil reload saat ada perubahan, jadi kebijakannya `.never`.
    /// Selama sesi berjalan, hitung mundur dilakukan sistem lewat `Text(timerInterval:)`.
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let snapshot = WidgetSnapshot.load() ?? .placeholder
        var entries = [Entry(date: .now, snapshot: snapshot)]
        if snapshot.state == .running, let end = snapshot.endDate, end > .now {
            entries.append(Entry(date: end, snapshot: snapshot, finished: true))
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

// MARK: - Tampilan

struct FocusBarWidgetView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemMedium:
            HStack(spacing: 16) {
                TimerPanel(entry: entry)
                Divider().overlay(.white.opacity(0.15))
                TasksPanel(snapshot: entry.snapshot)
            }
        default:
            TimerPanel(entry: entry)
        }
    }
}

private extension WidgetSnapshot {
    var tint: Color { phase == .focus ? .orange : .green }
    var phaseTitle: String { phase == .focus ? "Fokus" : String(localized: "Istirahat") }
    var phaseSymbol: String { phase == .focus ? "brain.head.profile" : "cup.and.saucer.fill" }
}

private struct TimerPanel: View {
    let entry: Entry
    private var snapshot: WidgetSnapshot { entry.snapshot }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(statusTitle, systemImage: entry.finished ? "checkmark.circle.fill" : snapshot.phaseSymbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(snapshot.tint)
                .lineLimit(1)

            timer
                .font(.system(size: 34, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .minimumScaleFactor(0.6)
                .lineLimit(1)

            if let task = snapshot.taskTitle, snapshot.state != .idle, !entry.finished {
                Text(task)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Hari ini")
                    Spacer()
                    Text("\(snapshot.todayMinutes)/\(snapshot.goalMinutes)m")
                        .monospacedDigit()
                }
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.6))
                ProgressView(value: snapshot.goalProgress)
                    .tint(snapshot.goalProgress >= 1 ? .green : .orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statusTitle: String {
        if entry.finished { return String(localized: "\(snapshot.phaseTitle) selesai") }
        switch snapshot.state {
        case .running: return snapshot.phaseTitle
        case .paused: return "Dijeda"
        case .idle: return String(localized: "Siap fokus")
        }
    }

    @ViewBuilder
    private var timer: some View {
        if snapshot.state == .running, let end = snapshot.endDate, !entry.finished {
            // Dihitung mundur oleh sistem setiap detik, tanpa reload timeline.
            Text(timerInterval: entry.date...max(entry.date, end), countsDown: true)
        } else if entry.finished {
            Text("00:00")
        } else {
            Text(snapshot.formattedRemaining)
        }
    }
}

private struct TasksPanel: View {
    let snapshot: WidgetSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tugas")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                if snapshot.streak > 0 {
                    Label("\(snapshot.streak) hari", systemImage: "flame.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
            if snapshot.openTasks.isEmpty {
                Text("Semua beres 🎉")
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.7))
            }
            ForEach(snapshot.openTasks, id: \.self) { task in
                HStack(spacing: 6) {
                    Image(systemName: "circle")
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.4))
                    Text(task)
                        .font(.callout)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if snapshot.openTaskCount > snapshot.openTasks.count {
                Text("+\(snapshot.openTaskCount - snapshot.openTasks.count) lainnya")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview(as: .systemMedium) {
    FocusBarWidget()
} timeline: {
    Entry(date: .now, snapshot: .placeholder)
}

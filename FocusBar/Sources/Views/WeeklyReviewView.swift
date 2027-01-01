//
//  WeeklyReviewView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData
import Charts
import UniformTypeIdentifiers

struct WeeklyReviewView: View {
    @Query(sort: \FocusSession.startedAt) private var sessions: [FocusSession]
    @State private var weekOffset = 0
    @State private var copied = false

    private var report: WeeklyReport {
        let date = Calendar.current.date(byAdding: .weekOfYear, value: weekOffset, to: .now) ?? .now
        return WeeklyReport(sessions: sessions.map(SessionSnapshot.init), weekContaining: date)
    }

    var body: some View {
        let report = report

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                summaryCards(report)
                heatmap(report)
                topTasks(report)
            }
            .padding(24)
        }
        .navigationTitle("Ringkasan Mingguan")
        .navigationSubtitle(report.rangeText)
        .toolbar {
            ToolbarItemGroup(placement: .navigation) {
                Button("Minggu sebelumnya", systemImage: "chevron.left") { weekOffset -= 1 }
                Button("Minggu berikutnya", systemImage: "chevron.right") { weekOffset += 1 }
                    .disabled(weekOffset >= 0)
            }
            ToolbarItemGroup {
                if weekOffset != 0 {
                    Button("Minggu ini") { weekOffset = 0 }
                }
                Button(copied ? "Tersalin" : "Salin Markdown",
                       systemImage: copied ? "checkmark" : "doc.on.doc") {
                    copy(report.markdown)
                }
                Button("Simpan…", systemImage: "square.and.arrow.down") {
                    save(report)
                }
            }
        }
    }

    // MARK: - Bagian

    private func summaryCards(_ report: WeeklyReport) -> some View {
        HStack(spacing: 12) {
            ReviewCard(
                title: String(localized: "Total fokus"),
                value: TimeInterval(report.totalMinutes * 60).shortDuration,
                detail: report.changeFromPreviousWeek.map { String(localized: "\($0 >= 0 ? "▲" : "▼") \(abs($0))% dari minggu lalu") }
                    ?? String(localized: "Minggu lalu kosong"),
                detailColor: (report.changeFromPreviousWeek ?? 0) >= 0 ? .green : .orange
            )
            ReviewCard(title: String(localized: "Sesi"), value: "\(report.sessionCount)",
                       detail: String(localized: "rata-rata \(report.averageSessionMinutes) menit"))
            ReviewCard(title: String(localized: "Hari terbaik"),
                       value: report.bestDay?.day.formatted(.dateTime.weekday(.wide)) ?? "–",
                       detail: report.bestDay.map { "\($0.minutes) menit" } ?? String(localized: "Belum ada sesi"))
            ReviewCard(title: String(localized: "Gangguan"), value: "\(report.distractions)",
                       detail: report.sessionCount > 0
                           ? String(format: String(localized: "%.1f per sesi"), Double(report.distractions) / Double(report.sessionCount))
                           : "–")
        }
    }

    private func heatmap(_ report: WeeklyReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Jam produktif")
                    .font(.headline)
                Spacer()
                if let peak = report.peakHour {
                    Text("Paling fokus sekitar \(String(format: "%02d.00", peak))")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            let labels = report.days.map { $0.formatted(.dateTime.weekday(.abbreviated)) }
            Chart {
                // Sel kosong digambar dulu supaya grid tetap utuh.
                ForEach(labels, id: \.self) { label in
                    ForEach(Array(report.hourRange), id: \.self) { hour in
                        RectangleMark(
                            x: .value("Hari", label),
                            y: .value("Jam", String(format: "%02d", hour))
                        )
                        .foregroundStyle(.quaternary.opacity(0.4))
                        .cornerRadius(3)
                    }
                }
                ForEach(report.heatmap.filter { report.hourRange.contains($0.hour) }) { cell in
                    RectangleMark(
                        x: .value("Hari", labels[cell.weekday]),
                        y: .value("Jam", String(format: "%02d", cell.hour))
                    )
                    .foregroundStyle(Color.orange.opacity(0.25 + 0.75 * min(1, cell.minutes / 60)))
                    .cornerRadius(3)
                }
            }
            .chartXScale(domain: labels)
            .chartYScale(domain: report.hourRange.map { String(format: "%02d", $0) })
            .frame(height: CGFloat(report.hourRange.count) * 18 + 30)

            HStack(spacing: 4) {
                Text("Sedikit")
                ForEach([0.25, 0.5, 0.75, 1.0], id: \.self) { opacity in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.orange.opacity(opacity))
                        .frame(width: 12, height: 12)
                }
                Text("60 menit")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private func topTasks(_ report: WeeklyReport) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tugas teratas")
                .font(.headline)
            if report.topTasks.isEmpty {
                Text("Belum ada sesi yang terhubung ke tugas. Klik ▶ di sebuah tugas untuk mulai fokus padanya.")
                    .foregroundStyle(.secondary)
            } else {
                let maximum = Double(report.topTasks.first?.minutes ?? 1)
                ForEach(report.topTasks) { task in
                    HStack(spacing: 12) {
                        Text(task.title)
                            .lineLimit(1)
                            .frame(width: 200, alignment: .leading)
                        GeometryReader { proxy in
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.orange.gradient)
                                .frame(width: max(4, proxy.size.width * Double(task.minutes) / maximum))
                        }
                        .frame(height: 14)
                        Text(TimeInterval(task.minutes * 60).shortDuration)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 60, alignment: .trailing)
                    }
                }
            }
        }
    }

    // MARK: - Ekspor

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            copied = false
        }
    }

    private func save(_ report: WeeklyReport) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        let stamp = report.week.start.formatted(.iso8601.year().month().day())
        panel.nameFieldStringValue = String(localized: "Ringkasan-Fokus-\(stamp).md")
        panel.canCreateDirectories = true
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? report.markdown.write(to: url, atomically: true, encoding: .utf8)
    }
}

private struct ReviewCard: View {
    let title: String
    let value: String
    let detail: String
    var detailColor: Color = .secondary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(detail)
                .font(.caption)
                .foregroundStyle(detailColor)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}

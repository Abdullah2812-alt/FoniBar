//
//  BuildsView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Charts
import SwiftData
import SwiftUI

struct BuildsView: View {
    @Query(sort: \BuildRecord.startedAt, order: .reverse) private var records: [BuildRecord]
    @State private var projectFilter: String?

    private var allEvents: [BuildEvent] { records.map(\.event) }

    private var events: [BuildEvent] {
        guard let projectFilter else { return allEvents }
        return allEvents.filter { $0.project == projectFilter }
    }

    private var projects: [String] {
        Array(Set(allEvents.map(\.project))).sorted()
    }

    var body: some View {
        let stats = BuildStats(builds: events)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if records.isEmpty {
                    ContentUnavailableView(
                        "Belum ada build",
                        systemImage: "hammer",
                        description: Text("Build project apa saja di Xcode. Fonibar membaca log build dari DerivedData secara otomatis.")
                    )
                    .padding(.top, 60)
                } else {
                    summary(stats)
                    dailyChart(stats)
                    HStack(alignment: .top, spacing: 20) {
                        projectList(stats)
                        slowest
                    }
                    recentList
                }
            }
            .padding(24)
        }
        .navigationTitle("Waktu Build")
        .toolbar {
            ToolbarItem {
                Picker("Project", selection: $projectFilter) {
                    Text("Semua project").tag(String?.none)
                    Divider()
                    ForEach(projects, id: \.self) { project in
                        Text(project).tag(String?.some(project))
                    }
                }
                .pickerStyle(.menu)
            }
        }
    }

    // MARK: - Bagian

    private func summary(_ stats: BuildStats) -> some View {
        let today = stats.today
        let week = stats.thisWeek
        return HStack(spacing: 12) {
            BuildCard(title: String(localized: "Hari ini"), value: stats.totalSeconds(today).buildDuration,
                      detail: "\(today.count) build", symbol: "hourglass")
            BuildCard(title: String(localized: "Minggu ini"), value: stats.totalSeconds(week).buildDuration,
                      detail: "\(week.count) build", symbol: "calendar")
            BuildCard(title: "Rata-rata", value: stats.averageSeconds(week).buildDuration,
                      detail: String(localized: "per build minggu ini"), symbol: "gauge.with.dots.needle.50percent")
            BuildCard(title: String(localized: "Gagal"), value: "\(stats.failureCount(week))",
                      detail: week.isEmpty ? "–" : String(localized: "dari \(week.count) build minggu ini"),
                      symbol: "xmark.octagon", tint: stats.failureCount(week) > 0 ? .red : .secondary)
        }
    }

    private func dailyChart(_ stats: BuildStats) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Menit menunggu build, 14 hari terakhir")
                .font(.headline)
            Chart(stats.lastDays(14)) { day in
                BarMark(
                    x: .value("Hari", day.day, unit: .day),
                    y: .value("Menit", day.minutes)
                )
                .foregroundStyle(.orange.gradient)
                .cornerRadius(3)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: 2)) {
                    AxisValueLabel(format: .dateTime.day().month(.abbreviated))
                }
            }
            .frame(height: 160)
        }
        .padding(16)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }

    private func projectList(_ stats: BuildStats) -> some View {
        let totals = stats.byProject(stats.thisWeek)
        let maxSeconds = totals.first?.seconds ?? 1
        return VStack(alignment: .leading, spacing: 10) {
            Text("Per project, minggu ini")
                .font(.headline)
            if totals.isEmpty {
                Text("Belum ada build minggu ini.")
                    .foregroundStyle(.secondary)
            }
            ForEach(totals) { total in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(total.project).lineLimit(1)
                        Spacer()
                        Text("\(total.seconds.buildDuration) · \(total.count)×")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    .font(.callout)
                    GeometryReader { proxy in
                        Capsule()
                            .fill(.orange.opacity(0.8))
                            .frame(width: max(4, proxy.size.width * total.seconds / maxSeconds))
                    }
                    .frame(height: 6)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }

    private var slowest: some View {
        let top = events.sorted { $0.duration > $1.duration }.prefix(5)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Build terlama")
                .font(.headline)
            ForEach(Array(top)) { build in
                HStack {
                    Image(systemName: build.status.symbol)
                        .foregroundStyle(color(for: build.status))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(build.scheme).lineLimit(1)
                        Text(build.start.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(build.duration.buildDuration)
                        .monospacedDigit()
                }
                .font(.callout)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }

    private var recentList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Riwayat")
                .font(.headline)
            ForEach(events.prefix(30)) { build in
                HStack(spacing: 10) {
                    Image(systemName: build.status.symbol)
                        .foregroundStyle(color(for: build.status))
                        .help(build.status.title)
                    Text(build.start.formatted(date: .abbreviated, time: .shortened))
                        .foregroundStyle(.secondary)
                        .frame(width: 140, alignment: .leading)
                    Text("\(build.project) › \(build.scheme)")
                        .lineLimit(1)
                    Spacer()
                    if build.errors > 0 {
                        Label("\(build.errors)", systemImage: "xmark.circle")
                            .foregroundStyle(.red)
                    }
                    if build.warnings > 0 {
                        Label("\(build.warnings)", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.yellow)
                    }
                    Text(build.duration.buildDuration)
                        .monospacedDigit()
                        .frame(width: 70, alignment: .trailing)
                }
                .font(.callout)
                Divider()
            }
        }
        .padding(16)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }

    private func color(for status: BuildStatus) -> Color {
        switch status {
        case .succeeded: .green
        case .failed: .red
        case .cancelled: .secondary
        }
    }
}

private struct BuildCard: View {
    let title: String
    let value: String
    let detail: String
    let symbol: String
    var tint: Color = .orange

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 12))
    }
}

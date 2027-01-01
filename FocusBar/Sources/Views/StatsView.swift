//
//  StatsView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData
import Charts

struct StatsView: View {
    @Query(sort: \FocusSession.startedAt, order: .reverse) private var sessions: [FocusSession]
    @AppStorage(Preferences.dailyGoalMinutesKey) private var dailyGoal = 120

    var body: some View {
        let stats = FocusStats(sessions: sessions)

        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 12) {
                    StatCard(title: String(localized: "Hari ini"), value: "\(stats.today)", unit: String(localized: "/ \(dailyGoal) menit"),
                             progress: Double(stats.today) / Double(max(dailyGoal, 1)))
                    StatCard(title: String(localized: "Minggu ini"), value: "\(stats.thisWeek)", unit: String(localized: "menit"))
                    StatCard(title: "Streak", value: "\(stats.streak)", unit: String(localized: "hari"))
                    StatCard(title: String(localized: "Gangguan hari ini"), value: "\(stats.distractionsToday)", unit: "kali")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("7 hari terakhir")
                        .font(.headline)
                    Chart {
                        ForEach(stats.lastDays(7)) { day in
                            BarMark(
                                x: .value("Hari", day.day, unit: .day),
                                y: .value("Menit", day.minutes)
                            )
                            .foregroundStyle(day.minutes >= dailyGoal ? Color.green.gradient : Color.accentColor.gradient)
                            .cornerRadius(4)
                        }
                        RuleMark(y: .value("Target", dailyGoal))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                            .foregroundStyle(.secondary)
                            .annotation(position: .top, alignment: .leading) {
                                Text("Target \(dailyGoal)m")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                    }
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .day)) {
                            AxisValueLabel(format: .dateTime.weekday(.abbreviated))
                        }
                    }
                    .frame(height: 200)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Sesi terakhir")
                        .font(.headline)
                    if sessions.isEmpty {
                        Text("Belum ada sesi. Mulai timer dari menu bar.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(sessions.prefix(10)) { session in
                            HStack {
                                Text(session.startedAt, format: .dateTime.weekday().day().month().hour().minute())
                                if let title = session.taskTitle {
                                    Text(title)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                if let branch = session.branch {
                                    Label(branch, systemImage: "arrow.triangle.branch")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if session.distractions > 0 {
                                    Label("\(session.distractions)", systemImage: "exclamationmark.triangle")
                                        .font(.caption)
                                        .foregroundStyle(.orange)
                                        .help("Gangguan selama sesi")
                                }
                                Text("\(Int(session.duration / 60)) menit")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            Divider()
                        }
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle("Statistik")
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let unit: String
    var progress: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.title.weight(.semibold))
                    .monospacedDigit()
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .overlay(alignment: .bottom) {
            if let progress {
                ProgressView(value: min(1, progress))
                    .tint(progress >= 1 ? .green : .orange)
                    .offset(y: 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }
}

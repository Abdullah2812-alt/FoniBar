//
//  GoalRing.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI
import SwiftData

struct GoalRing: View {
    var showsLabel = true
    var lineWidth: CGFloat = 2.5
    var size: CGFloat = 14

    @AppStorage(Preferences.dailyGoalMinutesKey) private var goal = 120
    @Query(sort: \FocusSession.startedAt, order: .reverse) private var sessions: [FocusSession]

    private var minutes: Int { FocusStats(sessions: sessions).today }
    private var progress: Double { min(1, Double(minutes) / Double(max(goal, 1))) }
    private var reached: Bool { minutes >= goal }

    var body: some View {
        HStack(spacing: 5) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.15), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(reached ? Color.green : .orange,
                            style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: size, height: size)

            if showsLabel {
                Text("\(minutes)/\(goal)m")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(reached ? .green : .secondary)
            }
        }
        .help("Target harian: \(minutes) dari \(goal) menit")
    }
}

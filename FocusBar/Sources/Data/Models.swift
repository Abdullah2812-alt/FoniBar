//
//  Models.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import SwiftData

@Model
final class FocusSession {
    var startedAt: Date
    var duration: TimeInterval
    var taskTitle: String?
    /// Berapa kali app pengalih dibuka selama sesi ini.
    var distractions: Int = 0
    /// Branch git project Xcode yang aktif saat sesi berjalan.
    var branch: String?

    init(startedAt: Date, duration: TimeInterval, taskTitle: String? = nil, distractions: Int = 0, branch: String? = nil) {
        self.startedAt = startedAt
        self.duration = duration
        self.taskTitle = taskTitle
        self.distractions = distractions
        self.branch = branch
    }
}

@Model
final class TaskItem {
    var title: String
    var isDone: Bool
    var createdAt: Date
    var completedAt: Date?
    var focusSeconds: TimeInterval = 0

    init(title: String) {
        self.title = title
        self.isDone = false
        self.createdAt = .now
    }

    func setDone(_ done: Bool) {
        isDone = done
        completedAt = done ? .now : nil
    }
}

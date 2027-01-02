//
//  NotchModel.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation

enum NotchAlert: Equatable {
    case distraction(DistractionAlert)
    case meeting(MeetingInfo)
    case welcomeBack(away: TimeInterval)
    case build(BuildEvent)
    case prayer(PrayerAlert)
    case update(ReleaseInfo)

    var duration: Duration {
        switch self {
        case .distraction: .seconds(8)
        case .meeting: .seconds(20)
        case .welcomeBack: .seconds(45)
        case .build(let build): build.status == .failed ? .seconds(15) : .seconds(8)
        case .prayer(let prayer): prayer.arrived ? .seconds(60) : .seconds(20)
        case .update: .seconds(20)
        }
    }
}

enum NotchFlash: Equatable {
    case charging
    case lowBattery

    var duration: Duration {
        switch self {
        case .charging: .seconds(4)
        case .lowBattery: .seconds(8)
        }
    }
}

@Observable
final class NotchModel {
    enum Tab { case focus, tray, clipboard }

    var isExpanded = false
    var tab: Tab = .focus
    var isDropTargeted = false
    var alert: NotchAlert?
    var flash: NotchFlash?
    var isEditing = false
    var notchSize = CGSize(width: 185, height: 32)
    var isVirtual = false

    static let virtualWidth: CGFloat = 96

    static let expandedSize = CGSize(width: 540, height: 196)
    static let wingWidth: CGFloat = 70
    static let windowSize = CGSize(width: 600, height: 230)

    func flashSize() -> CGSize {
        CGSize(width: notchSize.width + 180, height: notchSize.height + 40)
    }

    func collapsedSize(isLive: Bool) -> CGSize {
        isLive
            ? CGSize(width: notchSize.width + Self.wingWidth * 2, height: notchSize.height)
            : notchSize
    }
}

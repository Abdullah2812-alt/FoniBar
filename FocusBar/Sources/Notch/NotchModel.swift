//
//  NotchModel.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation

/// Hal penting yang membuat notch turun sendiri tanpa di-hover.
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

/// Kabar singkat yang membuat notch turun sedikit tanpa membuka panel penuh.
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
    /// Saat terisi, notch menampilkan alert, bukan isi biasa.
    var alert: NotchAlert?
    var flash: NotchFlash?
    var isEditing = false
    /// Ukuran notch fisik, dibaca dari NSScreen.
    var notchSize = CGSize(width: 185, height: 32)
    /// Layar tanpa notch (monitor eksternal): notch "digambar" sendiri di menu bar.
    var isVirtual = false

    /// Lebar notch virtual; tidak ada kamera yang perlu ditutupi, jadi cukup kecil.
    static let virtualWidth: CGFloat = 96

    static let expandedSize = CGSize(width: 540, height: 196)
    /// Lebar "sayap" kiri/kanan notch saat timer jalan.
    static let wingWidth: CGFloat = 70
    /// Window sedikit lebih besar dari panel expanded untuk ruang bayangan.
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

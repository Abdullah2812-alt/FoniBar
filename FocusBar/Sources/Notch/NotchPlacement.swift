//
//  NotchPlacement.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import CoreGraphics

nonisolated enum NotchPlacement: String, CaseIterable, Identifiable, Sendable {
    case automatic, followMouse, primary

    var id: Self { self }

    var title: String {
        switch self {
        case .automatic: String(localized: "Otomatis")
        case .followMouse: String(localized: "Ikuti mouse")
        case .primary: String(localized: "Layar utama")
        }
    }

    var detail: String {
        switch self {
        case .automatic: String(localized: "Layar yang punya notch; kalau tidak ada, layar utama")
        case .followMouse: String(localized: "Pindah ke layar tempat kursor berada")
        case .primary: String(localized: "Selalu di layar yang memuat menu bar")
        }
    }
}

/// Informasi layar secukupnya untuk memilih, supaya logikanya bisa dites tanpa NSScreen.
nonisolated struct ScreenCandidate: Equatable, Sendable {
    let frame: CGRect
    let hasNotch: Bool

    /// Seperti `frame.contains`, tapi tepi atas ikut dihitung: kursor yang
    /// menempel di tepi atas layar punya y == maxY.
    func contains(_ point: CGPoint) -> Bool {
        point.x >= frame.minX && point.x < frame.maxX && point.y >= frame.minY && point.y <= frame.maxY
    }
}

nonisolated enum NotchScreenChooser {
    /// Index layar yang dipakai. `screens[0]` adalah layar utama (yang memuat menu bar).
    static func choose(_ screens: [ScreenCandidate], placement: NotchPlacement, mouse: CGPoint) -> Int? {
        guard !screens.isEmpty else { return nil }
        let notched = screens.firstIndex(where: \.hasNotch)
        switch placement {
        case .automatic:
            return notched ?? 0
        case .primary:
            return 0
        case .followMouse:
            return screens.firstIndex { $0.contains(mouse) } ?? notched ?? 0
        }
    }

    /// Tinggi notch virtual: setinggi menu bar, dengan batas wajar kalau menu bar
    /// disembunyikan otomatis (selisihnya jadi 0).
    static func virtualHeight(frameMaxY: CGFloat, visibleMaxY: CGFloat) -> CGFloat {
        let menuBar = frameMaxY - visibleMaxY
        return (22...44).contains(menuBar) ? menuBar : 24
    }
}

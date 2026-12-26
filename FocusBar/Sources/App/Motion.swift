//
//  Motion.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftUI

/// Menghormati Kurangi gerakan: gerak diganti pudar singkat, perubahan tetap terlihat.
enum Motion {
    static var isReduced: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    static let fade = Animation.easeInOut(duration: 0.15)

    /// Untuk `withAnimation` di luar body view (tombol, aksi).
    static func animation(_ full: Animation = .default) -> Animation {
        isReduced ? fade : full
    }

    static func animation(_ full: Animation, reduced: Bool) -> Animation {
        reduced ? fade : full
    }
}

extension AnyTransition {
    static func scaled(_ scale: CGFloat = 0.92, anchor: UnitPoint = .center, reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .opacity.combined(with: .scale(scale: scale, anchor: anchor))
    }

    static func moved(edge: Edge, reduced: Bool) -> AnyTransition {
        reduced ? .opacity : .opacity.combined(with: .move(edge: edge))
    }
}

extension View {
    func numericTransition(reduced: Bool) -> some View {
        contentTransition(reduced ? .identity : .numericText())
    }
}

//
//  ChargingFlashContent.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Notch turun sebentar saat charger dicolok (persentase di kanan, baterai mengisi di bawah),
/// atau saat baterai lemah.
struct ChargingFlashContent: View {
    let state: PowerState?
    let isLowWarning: Bool
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fill: Double
    private let startsFilled: Bool
    @State private var shimmer = false

    /// `startsFilled` untuk pratinjau statis, tanpa animasi mengisi dari nol.
    init(state: PowerState?, isLowWarning: Bool = false, notchWidth: CGFloat, notchHeight: CGFloat, startsFilled: Bool = false) {
        self.state = state
        self.isLowWarning = isLowWarning
        self.startsFilled = startsFilled
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
        _fill = State(initialValue: startsFilled ? Double(state?.percent ?? 0) / 100 : 0)
    }

    private var percent: Int { state?.percent ?? 0 }
    private var tint: Color {
        if isLowWarning { return percent <= 10 ? .red : .orange }
        return percent <= 20 && state?.isFull != true ? .yellow : .green
    }
    private var symbol: String {
        guard isLowWarning else { return "bolt.fill" }
        return percent <= 10 ? "battery.0percent" : "battery.25percent"
    }
    private var status: String {
        isLowWarning ? String(localized: "Baterai lemah") : state?.statusText ?? String(localized: "Mengisi daya")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Image(systemName: symbol)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(tint)
                    .symbolEffect(.bounce, value: reduceMotion ? 0 : fill)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: notchWidth)
                Text("\(percent)%")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .numericTransition(reduced: reduceMotion)
                    .frame(maxWidth: .infinity)
            }
            .frame(height: notchHeight)

            HStack(spacing: 10) {
                Text(status)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                BatteryBar(fill: fill, tint: tint, shimmer: shimmer && !isLowWarning && state?.isCharging == true)
                    .frame(height: 12)
            }
            .padding(.horizontal, 18)
            .frame(maxHeight: .infinity)
        }
        .onAppear {
            guard !startsFilled else { return }
            guard !reduceMotion, !isLowWarning else {
                fill = Double(percent) / 100
                return
            }
            withAnimation(.easeOut(duration: 0.9).delay(0.15)) { fill = Double(percent) / 100 }
            withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false).delay(1)) { shimmer = true }
        }
        .onChange(of: percent) { _, value in
            withAnimation(Motion.animation(.easeOut(duration: 0.4), reduced: reduceMotion)) { fill = Double(value) / 100 }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLowWarning ? "\(status), \(percent) persen. Colok charger" : "\(status), \(percent) persen")
    }
}

private struct BatteryBar: View {
    let fill: Double
    let tint: Color
    let shimmer: Bool

    var body: some View {
        GeometryReader { proxy in
            let width = max(proxy.size.height, proxy.size.width * fill)
            ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.14))
                Capsule()
                    .fill(tint.gradient)
                    .frame(width: width)
                    .overlay {
                        // Kilau yang berjalan ke kanan selama masih mengisi.
                        LinearGradient(colors: [.clear, .white.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: 40)
                            .offset(x: shimmer ? width / 2 + 20 : -width / 2 - 20)
                            .opacity(shimmer ? 1 : 0)
                    }
                    .clipShape(Capsule())
            }
        }
    }
}

//
//  ChargingFlashContent.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Notch turun sebentar saat charger dicolok: persentase di kanan, baterai mengisi di bawah.
struct ChargingFlashContent: View {
    let state: PowerState?
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fill: Double
    @State private var shimmer = false

    /// `startsFilled` untuk pratinjau statis, tanpa animasi mengisi dari nol.
    init(state: PowerState?, notchWidth: CGFloat, notchHeight: CGFloat, startsFilled: Bool = false) {
        self.state = state
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
        _fill = State(initialValue: startsFilled ? Double(state?.percent ?? 0) / 100 : 0)
    }

    private var percent: Int { state?.percent ?? 0 }
    private var tint: Color { percent <= 20 && state?.isFull != true ? .yellow : .green }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Image(systemName: "bolt.fill")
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
                Text(state?.statusText ?? "Mengisi daya")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                BatteryBar(fill: fill, tint: tint, shimmer: shimmer && state?.isCharging == true)
                    .frame(height: 12)
            }
            .padding(.horizontal, 18)
            .frame(maxHeight: .infinity)
        }
        .onAppear {
            guard !reduceMotion else {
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
        .accessibilityLabel("\(state?.statusText ?? "Mengisi daya"), \(percent) persen")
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

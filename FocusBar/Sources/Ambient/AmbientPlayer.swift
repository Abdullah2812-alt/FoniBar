//
//  AmbientPlayer.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AVFoundation

nonisolated enum AmbientSound: String, CaseIterable, Identifiable {
    case off, white, pink, brown

    var id: Self { self }

    var title: String {
        switch self {
        case .off: "Mati"
        case .white: "White noise"
        case .pink: "Pink noise"
        case .brown: "Brown noise"
        }
    }

    var detail: String {
        switch self {
        case .off: ""
        case .white: String(localized: "Desis rata, seperti TV tanpa siaran")
        case .pink: String(localized: "Lebih lembut, seperti hujan")
        case .brown: String(localized: "Dalam dan berat, seperti air terjun")
        }
    }
}

/// Memutar noise yang dibuat langsung oleh kode, tanpa file audio.
final class AmbientPlayer {
    private var engine: AVAudioEngine?
    private var playing: AmbientSound = .off
    private var fadeTask: Task<Void, Never>?

    func play(_ sound: AmbientSound, volume: Float) {
        guard sound != .off else { return stop() }
        if sound == playing, let engine, engine.isRunning {
            fade(engine.mainMixerNode, to: volume)
            return
        }
        stop()

        let engine = AVAudioEngine()
        guard let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2) else { return }
        let source = Self.makeSourceNode(for: sound, format: format)
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0
        do {
            try engine.start()
        } catch {
            return
        }
        self.engine = engine
        playing = sound
        fade(engine.mainMixerNode, to: volume)
    }

    func stop() {
        fadeTask?.cancel()
        engine?.stop()
        engine = nil
        playing = .off
    }

    /// Naik pelan selama ±0,8 detik supaya tidak mengagetkan.
    private func fade(_ mixer: AVAudioMixerNode, to target: Float) {
        fadeTask?.cancel()
        fadeTask = Task {
            let start = mixer.outputVolume
            for step in 1...16 {
                try? await Task.sleep(for: .milliseconds(50))
                if Task.isCancelled { return }
                mixer.outputVolume = start + (target - start) * Float(step) / 16
            }
        }
    }

    /// `nonisolated` wajib: render block jalan di thread audio realtime, dan closure
    /// MainActor akan crash di Swift 6 karena pengecekan isolasi saat runtime.
    private nonisolated static func makeSourceNode(for sound: AmbientSound, format: AVAudioFormat) -> AVAudioSourceNode {
        let generator = NoiseGenerator(kind: sound)
        return AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for frame in 0..<Int(frameCount) {
                let sample = generator.next()
                for buffer in buffers {
                    buffer.mData?.assumingMemoryBound(to: Float.self)[frame] = sample
                }
            }
            return noErr
        }
    }
}

/// Generator noise untuk thread audio: tanpa alokasi, tanpa lock.
/// Hanya diakses dari satu thread (thread render), jadi aman sebagai @unchecked Sendable.
nonisolated final class NoiseGenerator: @unchecked Sendable {
    private let kind: AmbientSound
    private var seed: UInt32 = 0x9E37_79B9
    // State filter pink noise (Paul Kellet) dan brown noise.
    private var b0: Float = 0, b1: Float = 0, b2: Float = 0, b3: Float = 0
    private var b4: Float = 0, b5: Float = 0, b6: Float = 0
    private var brown: Float = 0

    init(kind: AmbientSound) {
        self.kind = kind
    }

    /// Angka acak -1...1 dengan xorshift: jauh lebih murah dari Float.random.
    private func white() -> Float {
        seed ^= seed << 13
        seed ^= seed >> 17
        seed ^= seed << 5
        return Float(seed) / Float(UInt32.max) * 2 - 1
    }

    func next() -> Float {
        let w = white()
        switch kind {
        case .off:
            return 0
        case .white:
            return w * 0.25
        case .pink:
            b0 = 0.99886 * b0 + w * 0.0555179
            b1 = 0.99332 * b1 + w * 0.0750759
            b2 = 0.96900 * b2 + w * 0.1538520
            b3 = 0.86650 * b3 + w * 0.3104856
            b4 = 0.55000 * b4 + w * 0.5329522
            b5 = -0.7616 * b5 - w * 0.0168980
            let pink = b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362
            b6 = w * 0.115926
            return pink * 0.06
        case .brown:
            brown = (brown + 0.02 * w) / 1.02
            return brown * 2.5
        }
    }
}

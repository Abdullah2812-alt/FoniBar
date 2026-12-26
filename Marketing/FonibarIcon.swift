// FonibarIcon.swift — menggambar ikon app Fonibar (kapsul notch biru) di semua ukuran macOS.
//
//   swiftc -parse-as-library FonibarIcon.swift -o /tmp/fonibaricon && /tmp/fonibaricon <folder AppIcon.appiconset>

import AppKit
import SwiftUI

private let navy = Color(red: 0.024, green: 0.133, blue: 0.31)
private let navyTop = Color(red: 0.07, green: 0.2, blue: 0.42)
private let blue = Color(red: 0.04, green: 0.52, blue: 1.0)
private let blueLight = Color(red: 0.45, green: 0.75, blue: 1.0)
private let track = Color(red: 0.17, green: 0.42, blue: 0.69)

/// Ikon pada kanvas 1024 (grid ikon macOS: badan 824×824 di tengah).
struct FonibarIcon: View {
    /// Ukuran kecil (16/32 px): detail kecil dibuang supaya tetap terbaca.
    var simple = false

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(LinearGradient(colors: [.white, Color(red: 0.9, green: 0.95, blue: 1)], startPoint: .top, endPoint: .bottom))
                .overlay(
                    RoundedRectangle(cornerRadius: 185, style: .continuous)
                        .strokeBorder(Color(red: 0.71, green: 0.83, blue: 0.96).opacity(0.7), lineWidth: 3)
                )
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.22), radius: 18, y: 12)

            capsule
        }
        .frame(width: 1024, height: 1024)
    }

    private var capsule: some View {
        ZStack {
            Capsule()
                .fill(LinearGradient(colors: [navyTop, navy], startPoint: .top, endPoint: .bottom))
                .overlay(Capsule().strokeBorder(.white.opacity(0.08), lineWidth: 4))
                .shadow(color: navy.opacity(0.35), radius: 30, y: 18)

            HStack(spacing: simple ? 0 : 44) {
                // Cincin progres timer.
                ZStack {
                    Circle().stroke(track, lineWidth: simple ? 46 : 32)
                    Circle()
                        .trim(from: 0, to: 0.3)
                        .stroke(LinearGradient(colors: [blueLight, blue], startPoint: .top, endPoint: .bottom),
                                style: StrokeStyle(lineWidth: simple ? 46 : 32, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: simple ? 150 : 128, height: simple ? 150 : 128)

                if simple {
                    Spacer()
                    Capsule().fill(blue).frame(width: 46, height: 120)
                } else {
                    Capsule().fill(.white).frame(width: 196, height: 50)
                    Spacer(minLength: 0)
                    HStack(alignment: .center, spacing: 22) {
                        Capsule().fill(blue).frame(width: 36, height: 110)
                        Capsule().fill(blue).frame(width: 36, height: 56)
                    }
                }
            }
            .padding(.horizontal, simple ? 90 : 76)
        }
        .frame(width: simple ? 700 : 660, height: simple ? 290 : 256)
    }
}

@main
struct Render {
    @MainActor static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        let sizes: [(String, Int)] = [
            ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
            ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
            ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
            ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
            ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
        ]
        for (name, pixels) in sizes {
            let renderer = ImageRenderer(content: FonibarIcon(simple: pixels <= 32))
            renderer.scale = CGFloat(pixels) / 1024
            guard let image = renderer.cgImage,
                  let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw CocoaError(.fileWriteUnknown)
            }
            try data.write(to: folder.appending(path: name))
            print(name, image.width)
        }
    }
}

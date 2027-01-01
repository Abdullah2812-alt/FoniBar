//
//  OnboardingView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

/// Tampil sekali saat FocusBar pertama kali dibuka; bisa dibuka lagi dari Pengaturan.
struct OnboardingView: View {
    private enum Step: Int, CaseIterable {
        case welcome, notch, permissions, commands
    }

    @Environment(\.dismissWindow) private var dismissWindow
    @State private var step = Step.welcome

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch step {
                case .welcome: WelcomeStep()
                case .notch: NotchStep()
                case .permissions: PermissionsStep()
                case .commands: CommandsStep()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 40)
            .padding(.top, 36)
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
            .id(step)

            Divider()
            HStack {
                HStack(spacing: 6) {
                    ForEach(Step.allCases, id: \.self) { item in
                        Capsule()
                            .fill(item == step ? Color.accentColor : Color.secondary.opacity(0.3))
                            .frame(width: item == step ? 18 : 6, height: 6)
                    }
                }
                Spacer()
                if step != .welcome {
                    Button("Kembali") { go(-1) }
                }
                if step == .commands {
                    Button("Mulai pakai", action: finish)
                        .keyboardShortcut(.defaultAction)
                } else {
                    Button("Lanjut") { go(1) }
                        .keyboardShortcut(.defaultAction)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .frame(width: 600, height: 540)
        .animation(.spring(response: 0.4, dampingFraction: 0.9), value: step)
    }

    private func go(_ delta: Int) {
        if let next = Step(rawValue: step.rawValue + delta) { step = next }
    }

    private func finish() {
        UserDefaults.standard.set(true, forKey: Preferences.onboardingDoneKey)
        dismissWindow(id: WindowID.onboarding)
    }
}

// MARK: - Langkah

private struct WelcomeStep: View {
    var body: some View {
        VStack(spacing: 18) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 112, height: 112)
            Text("Selamat datang di Fonibar")
                .font(.largeTitle.weight(.bold))
            Text("Timer fokus di notch Mac, lengkap dengan alat untuk developer iOS.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 12) {
                feature("timer", String(localized: "Sesi fokus & istirahat"), String(localized: "Pomodoro dengan target harian dan statistik"))
                feature("shield.lefthalf.filled", String(localized: "Penjaga fokus"), String(localized: "Diingatkan saat membuka app atau situs pengalih"))
                feature("hammer", String(localized: "Alat developer"), String(localized: "Waktu build, simulator, pembersih Xcode, info git"))
                feature("calendar", String(localized: "Sadar jadwal"), String(localized: "Sesi menyesuaikan meeting di kalender"))
            }
            .padding(.top, 8)
            Spacer(minLength: 0)
        }
    }

    private func feature(_ symbol: String, _ title: String, _ detail: String) -> some View {
        GridRow {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.headline)
                Text(detail).foregroundStyle(.secondary)
            }
        }
    }
}

private struct NotchStep: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            StepHeader(symbol: "rectangle.topthird.inset.filled", title: String(localized: "Semua ada di notch"),
                       subtitle: String(localized: "Tidak perlu membuka window apa pun untuk bekerja."))

            tip("cursorarrow.motionlines", String(localized: "Arahkan kursor ke notch"),
                String(localized: "Notch terbuka: timer, tugas, meeting berikutnya, dan status git."))
            tip("tray.and.arrow.down", String(localized: "Seret file ke notch"),
                String(localized: "Simpan sementara di Tray, lalu seret keluar ke app lain."))
            tip("keyboard", String(localized: "Tekan \(Preferences.hotKey.display) di mana saja"),
                String(localized: "Quick Capture: catat tugas atau jalankan perintah tanpa berpindah app."))
            tip("rectangle.grid.2x2", String(localized: "Tombol ▦ di notch"),
                String(localized: "Membuka Dashboard: statistik, ringkasan mingguan, dan alat developer."))
            Spacer(minLength: 0)
        }
    }

    private func tip(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(Color.accentColor)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).foregroundStyle(.secondary)
            }
        }
    }
}

private struct PermissionsStep: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(symbol: "lock.shield", title: String(localized: "Izin"),
                       subtitle: String(localized: "Semuanya opsional. Fitur yang izinnya tidak diberikan cukup tidak aktif."))
            PermissionsList()
            Spacer(minLength: 0)
        }
    }
}

private struct CommandsStep: View {
    private let commands: [(String, String)] = [
        (String(localized: "fokus 25"), String(localized: "Mulai fokus 25 menit")),
        ("beli kopi", String(localized: "Teks biasa jadi tugas")),
        ("branch", String(localized: "Tugas dari branch git aktif")),
        ("sim dark", String(localized: "Dark mode di simulator")),
        ("sim boot 16 pro", String(localized: "Nyalakan simulator")),
        (String(localized: "buka build"), String(localized: "Buka halaman Waktu Build")),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepHeader(symbol: "command", title: String(localized: "Perintah cepat"),
                       subtitle: String(localized: "Ketik di Quick Capture (\(Preferences.hotKey.display)) atau di field tugas notch."))
            VStack(spacing: 0) {
                ForEach(commands, id: \.0) { command, detail in
                    HStack {
                        Text(command)
                            .font(.system(.body, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 5))
                        Spacer()
                        Text(detail).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 7)
                    Divider()
                }
            }
            Text("Ketik sebagian saja; daftar saran muncul dan bisa dipilih dengan ↑↓ lalu Tab.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
    }
}

private struct StepHeader: View {
    let symbol: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 30))
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title.weight(.bold))
                Text(subtitle).foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 4)
    }
}

// MARK: - Daftar izin (dipakai juga di Pengaturan)

struct PermissionsList: View {
    private var center: PermissionCenter { AppServices.shared.permissions }
    @State private var busy: Permission?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(center.relevant) { permission in
                row(permission)
                Divider()
            }
        }
        .task {
            // Izin bisa diubah dari System Settings; cek ulang selama terlihat.
            while !Task.isCancelled {
                await center.refresh()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    private func row(_ permission: Permission) -> some View {
        let state = center.state(permission)
        return HStack(spacing: 12) {
            Image(systemName: permission.symbol)
                .frame(width: 24)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 1) {
                Text(permission.title)
                Text(permission.reason)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if busy == permission {
                ProgressView().controlSize(.small)
            } else {
                switch state {
                case .granted:
                    Label("Diizinkan", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                case .denied:
                    Button("Buka Settings") { request(permission) }
                        .help("Izin ini pernah ditolak; ubah di System Settings")
                case .unavailable:
                    Text("Tidak tersedia").foregroundStyle(.secondary)
                case .notDetermined, .appNotRunning:
                    Button(permission == .loginItem ? "Nyalakan" : "Izinkan") { request(permission) }
                        .buttonStyle(.borderedProminent)
                }
            }
        }
        .font(.callout)
        .padding(.vertical, 8)
    }

    private func request(_ permission: Permission) {
        busy = permission
        Task {
            await center.request(permission)
            busy = nil
        }
    }
}

//
//  DoctorView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import SwiftUI

struct DoctorView: View {
    private var doctor: EnvironmentDoctor { AppServices.shared.doctor }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if doctor.checks.isEmpty && doctor.isRunning {
                    ProgressView("Memeriksa tool developer…")
                        .frame(maxWidth: .infinity, minHeight: 200)
                } else {
                    VStack(spacing: 0) {
                        ForEach(doctor.checks) { check in
                            DoctorRow(check: check)
                            if check.id != doctor.checks.last?.id { Divider().padding(.leading, 44) }
                        }
                    }
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 10))
                    Text("Doctor hanya membaca: tidak ada yang dipasang atau diubah. Perintah perbaikan disalin agar kamu jalankan sendiri di Terminal.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle("Environment Doctor")
        .task {
            if doctor.lastRun == nil { await doctor.run() }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: doctor.worst.symbol)
                .font(.system(size: 30))
                .foregroundStyle(doctor.worst.color)
                .symbolRenderingMode(.hierarchical)
            VStack(alignment: .leading, spacing: 2) {
                Text(summary).font(.title3.weight(.semibold))
                if let lastRun = doctor.lastRun {
                    Text("Diperiksa \(lastRun, format: .relative(presentation: .named))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if doctor.isRunning { ProgressView().controlSize(.small) }
            Button("Periksa ulang", systemImage: "arrow.clockwise") {
                Task { await doctor.run() }
            }
            .disabled(doctor.isRunning)
        }
    }

    private var summary: String {
        if doctor.checks.isEmpty { return String(localized: "Memeriksa…") }
        switch doctor.attentionCount {
        case 0: return String(localized: "Semua siap dipakai")
        case 1: return "1 hal perlu perhatian"
        case let count: return "\(count) hal perlu perhatian"
        }
    }
}

private struct DoctorRow: View {
    let check: DoctorCheck
    @State private var copied = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: check.symbol)
                .frame(width: 20)
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(check.title).fontWeight(.medium)
                    Spacer()
                    Text(check.detail)
                        .font(.callout.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: check.status.symbol)
                        .foregroundStyle(check.status.color)
                        .help(check.status.label)
                }
                if let problem = check.problem {
                    Text(problem).font(.callout)
                }
                if let advice = check.advice {
                    Text(advice).font(.callout).foregroundStyle(.secondary)
                }
                if let fix = check.fix { fixView(fix) }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .textSelection(.enabled)
    }

    @ViewBuilder
    private func fixView(_ fix: DoctorCheck.Fix) -> some View {
        switch fix {
        case .command(let command):
            HStack {
                Text(command).font(.callout.monospaced())
                Spacer()
                Button(copied ? "Disalin" : "Salin", systemImage: copied ? "checkmark" : "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(command, forType: .string)
                    copied = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copied = false
                    }
                }
                .controlSize(.small)
            }
            .padding(8)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
        case .link(let url):
            Button("Buka \(url.host() ?? "tautan")", systemImage: "arrow.up.right.square") {
                NSWorkspace.shared.open(url)
            }
            .controlSize(.small)
        case .openStorage:
            Button("Buka Penyimpanan Xcode", systemImage: "internaldrive") {
                AppServices.shared.dashboardRouter.section = .storage
            }
            .controlSize(.small)
        }
    }
}

extension DoctorCheck.Status {
    var symbol: String {
        switch self {
        case .ok: "checkmark.circle.fill"
        case .info: "info.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .problem: "xmark.octagon.fill"
        }
    }

    var color: Color {
        switch self {
        case .ok: .green
        case .info: .secondary
        case .warning: .orange
        case .problem: .red
        }
    }

    var label: String {
        switch self {
        case .ok: "Siap"
        case .info: "Info"
        case .warning: "Perlu perhatian"
        case .problem: "Bermasalah"
        }
    }
}

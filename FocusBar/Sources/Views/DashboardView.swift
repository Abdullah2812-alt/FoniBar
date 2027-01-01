//
//  DashboardView.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct DashboardView: View {
    enum Section: String, CaseIterable, Identifiable {
        case stats = "Statistik"
        case review = "Ringkasan Mingguan"
        case tasks = "Tugas"
        case storage = "Penyimpanan Xcode"
        case simulators = "Simulator"
        case builds = "Waktu Build"
        case doctor = "Environment Doctor"
        case profiles = "Provisioning Profile"
        case projects = "Project"
        case ports = "Port"
        case snippets = "Snippet"

        var id: Self { self }

        var title: String {
            switch self {
            case .stats: String(localized: "Statistik")
            case .review: String(localized: "Ringkasan Mingguan")
            case .tasks: String(localized: "Tugas")
            case .storage: String(localized: "Penyimpanan Xcode")
            case .simulators: String(localized: "Simulator")
            case .builds: String(localized: "Waktu Build")
            case .doctor: String(localized: "Environment Doctor")
            case .profiles: String(localized: "Provisioning Profile")
            case .projects: String(localized: "Project")
            case .ports: String(localized: "Port")
            case .snippets: String(localized: "Snippet")
            }
        }

        static let focus: [Section] = [.stats, .review, .tasks]
        static let developer: [Section] = [.projects, .snippets, .ports, .builds, .storage, .simulators, .profiles, .doctor]
        var symbol: String {
            switch self {
            case .stats: "chart.bar.xaxis"
            case .review: "calendar"
            case .tasks: "checklist"
            case .storage: "internaldrive"
            case .simulators: "iphone"
            case .builds: "hammer"
            case .doctor: "stethoscope"
            case .profiles: "checkmark.seal"
            case .projects: "folder"
            case .ports: "network"
            case .snippets: "terminal"
            }
        }
    }

    @Bindable private var router = AppServices.shared.dashboardRouter

    var body: some View {
        NavigationSplitView {
            List(selection: $router.section) {
                SwiftUI.Section("Fokus") {
                    ForEach(Section.focus) { section in
                        Label(section.title, systemImage: section.symbol)
                    }
                }
                SwiftUI.Section("Developer") {
                    ForEach(Section.developer) { section in
                        Label(section.title, systemImage: section.symbol)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 160, ideal: 180)
            .safeAreaInset(edge: .bottom) {
                SettingsLink {
                    Label("Pengaturan", systemImage: "gearshape")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.borderless)
                .padding(12)
            }
        } detail: {
            switch router.section {
            case .tasks: TasksView()
            case .review: WeeklyReviewView()
            case .storage: XcodeStorageView()
            case .simulators: SimulatorsView()
            case .builds: BuildsView()
            case .doctor: DoctorView()
            case .profiles: ProfilesView()
            case .projects: ProjectsView()
            case .ports: PortsView()
            case .snippets: SnippetsView()
            default: StatsView()
            }
        }
    }
}

/// Halaman Dashboard yang dipilih, disimpan di luar view supaya bisa
/// diubah dari Quick Capture ("buka build") dan dari notch.
@Observable
final class DashboardRouter {
    var section: DashboardView.Section? = .stats
}

//
//  RepoRow.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import SwiftUI

struct RepoRow: View {
    private var git: GitService { AppServices.shared.git }

    var body: some View {
        if let repo = git.status {
            HStack(spacing: 8) {
                Image(systemName: "arrow.triangle.branch")
                    .foregroundStyle(.purple)
                Text(repo.branchLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                if repo.totalChanges > 0 {
                    Label("\(repo.totalChanges)", systemImage: "circle.fill")
                        .labelStyle(CompactLabelStyle())
                        .foregroundStyle(.orange)
                        .help("\(repo.changed) berubah, \(repo.untracked) file baru")
                }
                if repo.ahead > 0 {
                    Text("↑\(repo.ahead)")
                        .help("\(repo.ahead) commit belum di-push")
                }
                if repo.behind > 0 {
                    Text("↓\(repo.behind)")
                        .foregroundStyle(.cyan)
                        .help("\(repo.behind) commit baru di remote")
                }
            }
            .monospacedDigit()
            .help(tooltip(repo))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(AccessibilityText.repo(branch: repo.branchLabel, changed: repo.totalChanges,
                                                       ahead: repo.ahead, behind: repo.behind))
        }
    }

    private func tooltip(_ repo: RepoStatus) -> String {
        var lines = ["\(repo.name) · \(repo.branchLabel)"]
        if let subject = repo.lastCommitSubject, let date = repo.lastCommitDate {
            lines.append(String(localized: "Commit terakhir \(date.formatted(.relative(presentation: .named))): \(subject)"))
        }
        if !repo.hasUpstream { lines.append(String(localized: "Branch belum punya upstream")) }
        return lines.joined(separator: "\n")
    }
}

private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon.font(.system(size: 6))
            configuration.title
        }
    }
}

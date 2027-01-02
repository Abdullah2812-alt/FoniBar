//
//  DistractionGuard.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Observation

struct DistractionAlert: Equatable {
    let bundleID: String
    let appName: String
    let pid: pid_t
    var site: String?

    var key: String { site ?? bundleID }
}

@Observable
final class DistractionGuard {
    private(set) var deniedBrowsers: Set<String> = []

    @ObservationIgnored var onDistraction: ((DistractionAlert) -> Void)?

    @ObservationIgnored private let timer: FocusTimer
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var snoozedUntil: [String: Date] = [:]
    @ObservationIgnored private var lastAlertAt: [String: Date] = [:]

    private static let siteCooldown: TimeInterval = 60

    init(timer: FocusTimer) {
        self.timer = timer
    }

    func start() {
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  let bundleID = app.bundleIdentifier else { return }
            let alert = DistractionAlert(
                bundleID: bundleID,
                appName: app.localizedName ?? bundleID,
                pid: app.processIdentifier
            )
            MainActor.assumeIsolated {
                self?.appActivated(alert)
            }
        }

        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2), tolerance: .milliseconds(500))
                await self?.checkBrowser()
            }
        }
    }

    func snooze(_ alert: DistractionAlert, minutes: Int = 5) {
        snoozedUntil[alert.key] = .now.addingTimeInterval(TimeInterval(minutes * 60))
    }

    func dismissSource(of alert: DistractionAlert) {
        if alert.site != nil {
            Task { await BrowserBridge.closeActiveTab(bundleID: alert.bundleID) }
        } else {
            NSRunningApplication(processIdentifier: alert.pid)?.hide()
        }
    }

    func retryPermission(for bundleID: String) {
        deniedBrowsers.remove(bundleID)
    }

    private var isFocusing: Bool {
        AppServices.shared.guardEnabled && timer.state == .running && timer.phase == .focus
    }

    private func isSnoozed(_ key: String) -> Bool {
        if let until = snoozedUntil[key], until > .now { return true }
        return false
    }

    private func appActivated(_ alert: DistractionAlert) {
        guard isFocusing,
              Preferences.blockedApps.contains(alert.bundleID),
              !isSnoozed(alert.key) else { return }
        report(alert)
    }

    private func checkBrowser() async {
        guard isFocusing,
              !Preferences.blockedSites.isEmpty,
              let app = NSWorkspace.shared.frontmostApplication,
              let bundleID = app.bundleIdentifier,
              BrowserBridge.isSupported(bundleID),
              !deniedBrowsers.contains(bundleID) else { return }

        switch await BrowserBridge.activeTabURL(bundleID: bundleID) {
        case .url(let url):
            guard let host = url.host(),
                  let domain = SiteMatcher.match(host: host, in: Preferences.blockedSites),
                  !isSnoozed(domain) else { return }
            if let last = lastAlertAt[domain], Date.now.timeIntervalSince(last) < Self.siteCooldown {
                return
            }
            guard isFocusing else { return }
            report(DistractionAlert(
                bundleID: bundleID,
                appName: app.localizedName ?? bundleID,
                pid: app.processIdentifier,
                site: domain
            ))
        case .denied:
            deniedBrowsers.insert(bundleID)
        case .noWindow, .failed:
            break
        }
    }

    private func report(_ alert: DistractionAlert) {
        lastAlertAt[alert.key] = .now
        timer.noteDistraction()
        onDistraction?(alert)
    }
}

enum AppLookup {
    static func url(for bundleID: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    static func name(for bundleID: String) -> String {
        guard let url = url(for: bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "")
    }

    static func icon(for bundleID: String) -> NSImage {
        if let url = url(for: bundleID) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil) ?? NSImage()
    }
}

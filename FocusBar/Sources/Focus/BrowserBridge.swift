//
//  BrowserBridge.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit

nonisolated enum BrowserBridge {
    enum Family: Sendable {
        case safari, chromium

        var activeTab: String { self == .safari ? "current tab" : "active tab" }
    }

    enum TabResult: Sendable {
        case url(URL)
        case noWindow
        case denied
        case failed
    }

    static let supported: [String: Family] = [
        "com.apple.Safari": .safari,
        "com.apple.SafariTechnologyPreview": .safari,
        "com.google.Chrome": .chromium,
        "com.google.Chrome.canary": .chromium,
        "com.brave.Browser": .chromium,
        "com.microsoft.edgemac": .chromium,
        "company.thebrowser.Browser": .chromium,
        "com.vivaldi.Vivaldi": .chromium,
        "com.operasoftware.Opera": .chromium,
    ]

    static func isSupported(_ bundleID: String) -> Bool {
        supported[bundleID] != nil
    }

    static func activeTabURL(bundleID: String) async -> TabResult {
        guard let family = supported[bundleID] else { return .failed }
        let source = """
        tell application id "\(bundleID)"
            if (count of windows) is 0 then return ""
            return URL of \(family.activeTab) of front window
        end tell
        """
        return await Task.detached(priority: .utility) { run(source) }.value
    }

    static func allTabs(bundleID: String) async -> [(title: String, url: String)] {
        guard let family = supported[bundleID] else { return [] }
        let titleProperty = family == .safari ? "name" : "title"
        let source = """
        tell application id "\(bundleID)"
            set output to ""
            repeat with w in windows
                repeat with t in tabs of w
                    set output to output & (\(titleProperty) of t) & linefeed & (URL of t) & linefeed
                end repeat
            end repeat
            return output
        end tell
        """
        let output = await Task.detached(priority: .utility) { () -> String? in
            guard let script = NSAppleScript(source: source) else { return nil }
            var error: NSDictionary?
            let result = script.executeAndReturnError(&error)
            return error == nil ? result.stringValue : nil
        }.value
        return output.map(NowPlayingParser.parseTabList) ?? []
    }

    static func closeActiveTab(bundleID: String) async {
        guard let family = supported[bundleID] else { return }
        let source = """
        tell application id "\(bundleID)"
            if (count of windows) > 0 then close \(family.activeTab) of front window
        end tell
        """
        _ = await Task.detached(priority: .userInitiated) { run(source) }.value
    }

    private static func run(_ source: String) -> TabResult {
        guard let script = NSAppleScript(source: source) else { return .failed }
        var error: NSDictionary?
        let output = script.executeAndReturnError(&error)
        if let error {
            let code = error[NSAppleScript.errorNumber] as? Int
            return code == -1743 ? .denied : .failed
        }
        guard let text = output.stringValue, !text.isEmpty else { return .noWindow }
        return URL(string: text).map(TabResult.url) ?? .failed
    }
}

nonisolated enum SiteMatcher {
    static func normalize(_ input: String) -> String? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let range = text.range(of: "://") {
            text = String(text[range.upperBound...])
        }
        let separators: Set<Character> = ["/", "?", "#", ":"]
        text = String(text.prefix { !separators.contains($0) })
        if text.hasPrefix("www.") {
            text.removeFirst(4)
        }
        guard text.contains("."), !text.hasPrefix("."), !text.hasSuffix("."),
              !text.contains(" ") else { return nil }
        return text
    }

    static func match(host: String, in domains: [String]) -> String? {
        let host = host.lowercased()
        return domains.first { host == $0 || host.hasSuffix("." + $0) }
    }
}

//
//  ProjectLauncher.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import Foundation
import Observation

/// Satu project yang pernah dibuka di Xcode atau editor turunan VS Code.
nonisolated struct DevProject: Identifiable, Equatable, Sendable {
    enum Kind: String, Sendable {
        case flutter = "Flutter"
        case reactNative = "React Native"
        case ios = "iOS"
        case swiftPackage = "Swift Package"
        case android = "Android"
        case node = "Node"
        case folder = "Folder"

        var symbol: String {
            switch self {
            case .flutter: "bird"
            case .reactNative: "atom"
            case .ios: "iphone"
            case .swiftPackage: "shippingbox"
            case .android: "apps.iphone"
            case .node: "curlybraces"
            case .folder: "folder"
            }
        }
    }

    let root: URL
    var name: String
    var kind: Kind
    /// .xcworkspace atau .xcodeproj yang terakhir dibuka (atau ditemukan).
    var xcodeFile: URL?
    var lastOpened: Date
    /// Editor yang terakhir membukanya: "xcode" atau id editor.
    var lastApp: String
    /// Folder yang dibuka tiap editor (bisa subfolder, misalnya "ios").
    var editorFolders: [String: URL]
    var branch: String?

    var id: String { root.path }
}

nonisolated struct ProjectEditor: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let appURL: URL
}

nonisolated enum EditorCatalog {
    static let xcodeID = "xcode"

    /// Folder Application Support turunan VS Code → nama app.
    static let vscodeFamily: [(storage: String, app: String)] = [
        ("Code", "Visual Studio Code"), ("Cursor", "Cursor"), ("Windsurf", "Windsurf"),
        ("Kiro", "Kiro"), ("Antigravity", "Antigravity"), ("Antigravity IDE", "Antigravity IDE"),
    ]

    static func app(named name: String) -> URL? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return ["/Applications", home.appending(path: "Applications").path]
            .map { URL(filePath: "\($0)/\(name).app") }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Editor yang terpasang, Xcode dulu.
    static func installed() -> [ProjectEditor] {
        var result: [ProjectEditor] = []
        if let xcode = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.dt.Xcode") {
            result.append(.init(id: xcodeID, name: "Xcode", appURL: xcode))
        }
        for entry in vscodeFamily {
            if let url = app(named: entry.app) { result.append(.init(id: entry.storage, name: entry.app, appURL: url)) }
        }
        if let studio = app(named: "Android Studio") { result.append(.init(id: "android-studio", name: "Android Studio", appURL: studio)) }
        return result
    }
}

// MARK: - Pemindai murni

nonisolated enum ProjectScanner {
    /// Satu jejak "project ini dibuka oleh app X pada waktu Y".
    struct Sighting: Equatable, Sendable {
        let path: String
        let app: String
        let date: Date
    }

    /// Path .xcodeproj/.xcworkspace dari URL file di riwayat Xcode. URL file di dalam
    /// project (misalnya .swift) dipotong sampai bundle project-nya.
    static func xcodePaths(fromHistory strings: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for string in strings where string.hasPrefix("file://") {
            guard let path = URL(string: string)?.path,
                  let range = path.range(of: #"^.*?\.(xcworkspace|xcodeproj)"#, options: .regularExpression) else { continue }
            let bundle = String(path[range])
            // project.xcworkspace di dalam .xcodeproj adalah bagian internal.
            if bundle.hasSuffix("/project.xcworkspace") || bundle.hasSuffix("Pods.xcodeproj") { continue }
            if seen.insert(bundle).inserted { result.append(bundle) }
        }
        return result
    }

    /// Semua string di plist (biner atau NSKeyedArchiver), berapa pun dalamnya.
    static func strings(in object: Any) -> [String] {
        switch object {
        case let string as String: [string]
        case let array as [Any]: array.flatMap(strings(in:))
        case let dict as [String: Any]: dict.values.flatMap(strings(in:))
        default: []
        }
    }

    /// workspace.json milik VS Code: {"folder": "file:///..."} atau {"workspace": "file:///x.code-workspace"}.
    static func vscodeFolder(fromWorkspaceJSON data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let folder = object["folder"] as? String, let url = URL(string: folder), url.isFileURL { return url.path }
        if let workspace = object["workspace"] as? String, let url = URL(string: workspace), url.isFileURL {
            return url.deletingLastPathComponent().path
        }
        return nil
    }

    /// Tempat yang bukan project milik pengguna.
    static func isExcluded(_ path: String, home: String) -> Bool {
        let blocked = ["/Pods/", "/DerivedData/", "/.cache/", "/Library/", "/.Trash/", "/node_modules/", "/.build/"]
        return path == home || !path.hasPrefix(home + "/") || blocked.contains { path.contains($0) }
    }

    /// Root project: folder dengan .git terdekat (maksimal 4 tingkat ke atas, tidak sampai home),
    /// kalau tidak ada, folder itu sendiri.
    static func root(for folder: String, home: String, exists: (String) -> Bool) -> String {
        var current = folder
        for _ in 0...4 {
            if exists("\(current)/.git") { return current }
            let parent = (current as NSString).deletingLastPathComponent
            if parent == home || parent == current || !parent.hasPrefix(home) { break }
            current = parent
        }
        return folder
    }

    /// Jenis project dari file penanda di folder-folder antara tempat dibuka dan root.
    static func kind(folders: [String], exists: (String) -> Bool, contents: (String) -> [String]) -> DevProject.Kind {
        func any(_ file: String) -> Bool { folders.contains { exists("\($0)/\(file)") } }
        let names = folders.flatMap(contents)
        let hasXcode = names.contains { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") }
            || folders.contains { contents("\($0)/ios").contains { $0.hasSuffix(".xcworkspace") || $0.hasSuffix(".xcodeproj") } }
        if any("pubspec.yaml") { return .flutter }
        if any("package.json") && (any("ios") || any("app.json")) && hasXcode { return .reactNative }
        if hasXcode { return .ios }
        if any("Package.swift") { return .swiftPackage }
        if any("build.gradle") || any("build.gradle.kts") || any("settings.gradle") || any("settings.gradle.kts") { return .android }
        if any("package.json") { return .node }
        return .folder
    }

    /// "ios", "android", "app" saja tidak jelas; tampilkan bersama folder induknya.
    static func displayName(for root: String) -> String {
        let name = (root as NSString).lastPathComponent
        let generic: Set = ["ios", "android", "app", "apps", "mobile", "client", "frontend", "backend", "web", "src", "macos"]
        guard generic.contains(name.lowercased()) else { return name }
        let parent = ((root as NSString).deletingLastPathComponent as NSString).lastPathComponent
        return "\(parent)/\(name)"
    }

    /// Folder git sebenarnya: .git biasa, atau file ".git" berisi "gitdir: ..." (submodule, worktree).
    static func gitDirectory(for root: String, read: (String) -> String?) -> String? {
        let dotGit = "\(root)/.git"
        guard let text = read(dotGit) else {
            return read("\(dotGit)/HEAD") != nil ? dotGit : nil
        }
        guard let line = text.split(whereSeparator: \.isNewline).first, line.hasPrefix("gitdir: ") else { return nil }
        let path = String(line.dropFirst("gitdir: ".count)).trimmingCharacters(in: .whitespaces)
        return path.hasPrefix("/") ? path : ((root as NSString).appendingPathComponent(path) as NSString).standardizingPath
    }

    static func branch(fromHEAD text: String) -> String? {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard line.hasPrefix("ref: refs/heads/") else { return line.isEmpty ? nil : "(detached)" }
        return String(line.dropFirst("ref: refs/heads/".count))
    }

    /// Project yang cocok dengan teks: awalan nama dulu, lalu yang mengandung.
    static func match(_ query: String, in projects: [DevProject]) -> [DevProject] {
        let query = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return projects }
        let prefix = projects.filter { $0.name.lowercased().hasPrefix(query) }
        let contains = projects.filter { !$0.name.lowercased().hasPrefix(query) && $0.name.lowercased().contains(query) }
        let path = projects.filter { !$0.name.lowercased().contains(query) && $0.root.path.lowercased().contains(query) }
        return prefix + contains + path
    }

    /// Gabungkan jejak dari semua app jadi daftar project, terbaru dulu.
    static func merge(_ sightings: [Sighting], home: String, fileManager: FileManager = .default) -> [DevProject] {
        let exists: (String) -> Bool = { fileManager.fileExists(atPath: $0) }
        let contents: (String) -> [String] = { (try? fileManager.contentsOfDirectory(atPath: $0)) ?? [] }
        var byRoot: [String: DevProject] = [:]

        for sighting in sightings.sorted(by: { $0.date > $1.date }) {
            guard !isExcluded(sighting.path, home: home), exists(sighting.path) else { continue }
            let isXcodeFile = sighting.path.hasSuffix(".xcodeproj") || sighting.path.hasSuffix(".xcworkspace")
            let folder = isXcodeFile ? (sighting.path as NSString).deletingLastPathComponent : sighting.path
            let rootPath = root(for: folder, home: home, exists: exists)

            var project = byRoot[rootPath] ?? DevProject(
                root: URL(filePath: rootPath), name: displayName(for: rootPath), kind: .folder,
                xcodeFile: nil, lastOpened: sighting.date, lastApp: sighting.app, editorFolders: [:]
            )
            if isXcodeFile, project.xcodeFile == nil {
                project.xcodeFile = preferredXcodeFile(for: sighting.path, contents: contents)
            } else if !isXcodeFile, project.editorFolders[sighting.app] == nil {
                project.editorFolders[sighting.app] = URL(filePath: sighting.path)
            }
            byRoot[rootPath] = project
        }

        return byRoot.values.map { project in
            var project = project
            let chain = folders(from: project, home: home)
            project.kind = kind(folders: chain, exists: exists, contents: contents)
            if project.xcodeFile == nil { project.xcodeFile = findXcodeFile(in: project, contents: contents) }
            if let gitDir = gitDirectory(for: project.root.path, read: { try? String(contentsOfFile: $0, encoding: .utf8) }),
               let head = try? String(contentsOfFile: "\(gitDir)/HEAD", encoding: .utf8) {
                project.branch = branch(fromHEAD: head)
            }
            return project
        }
        .sorted { $0.lastOpened > $1.lastOpened }
    }

    /// .xcodeproj yang punya .xcworkspace di sebelahnya (CocoaPods) harus dibuka lewat workspace.
    static func preferredXcodeFile(for path: String, contents: (String) -> [String]) -> URL {
        guard path.hasSuffix(".xcodeproj") else { return URL(filePath: path) }
        let folder = (path as NSString).deletingLastPathComponent
        if let workspace = contents(folder).first(where: { $0.hasSuffix(".xcworkspace") }) {
            return URL(filePath: "\(folder)/\(workspace)")
        }
        return URL(filePath: path)
    }

    /// Project Flutter/RN yang hanya pernah dibuka di editor: cari Xcode di ios/.
    static func findXcodeFile(in project: DevProject, contents: (String) -> [String]) -> URL? {
        for folder in [project.root.path, "\(project.root.path)/ios"] {
            let names = contents(folder)
            if let workspace = names.first(where: { $0.hasSuffix(".xcworkspace") }) { return URL(filePath: "\(folder)/\(workspace)") }
            if let xcodeproj = names.first(where: { $0.hasSuffix(".xcodeproj") }) { return URL(filePath: "\(folder)/\(xcodeproj)") }
        }
        return nil
    }

    private static func folders(from project: DevProject, home: String) -> [String] {
        var result = [project.root.path]
        let opened = project.editorFolders.values.map(\.path) + [project.xcodeFile.map { $0.deletingLastPathComponent().path }].compactMap { $0 }
        for start in opened {
            var current = start
            while current.hasPrefix(project.root.path + "/"), !result.contains(current) {
                result.append(current)
                current = (current as NSString).deletingLastPathComponent
            }
        }
        return result
    }
}

// MARK: - Membaca jejak dari disk

nonisolated enum ProjectSources {
    static func sightings(home: URL) -> [ProjectScanner.Sighting] {
        xcode(home: home) + vscodeFamily(home: home)
    }

    static func xcode(home: URL) -> [ProjectScanner.Sighting] {
        var paths: [String] = []
        var derivedDates: [String: Date] = [:]

        let history = home.appending(path: "Library/Developer/Xcode/UserData/IDEEditorInteractivityHistory")
        if let data = try? Data(contentsOf: history),
           let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) {
            paths += ProjectScanner.xcodePaths(fromHistory: ProjectScanner.strings(in: plist))
        }

        let derived = home.appending(path: "Library/Developer/Xcode/DerivedData")
        for folder in (try? FileManager.default.contentsOfDirectory(at: derived, includingPropertiesForKeys: nil)) ?? [] {
            guard let info = NSDictionary(contentsOf: folder.appending(path: "info.plist")),
                  let path = info["WorkspacePath"] as? String else { continue }
            if !paths.contains(path) { paths.append(path) }
            if let date = info["LastAccessedDate"] as? Date { derivedDates[path] = date }
        }

        return paths.map { path in
            .init(path: path, app: EditorCatalog.xcodeID, date: max(userStateDate(of: path) ?? .distantPast, derivedDates[path] ?? .distantPast,
                                                                    modificationDate(path) ?? .distantPast))
        }
    }

    /// Xcode menyimpan posisi jendela tiap pengguna; file ini berubah setiap project dibuka.
    static func userStateDate(of path: String) -> Date? {
        let base = path.hasSuffix(".xcodeproj") ? "\(path)/project.xcworkspace/xcuserdata" : "\(path)/xcuserdata"
        let users = (try? FileManager.default.contentsOfDirectory(atPath: base)) ?? []
        return users.compactMap { modificationDate("\(base)/\($0)/UserInterfaceState.xcuserstate") }.max()
    }

    static func vscodeFamily(home: URL) -> [ProjectScanner.Sighting] {
        EditorCatalog.vscodeFamily.flatMap { entry -> [ProjectScanner.Sighting] in
            let storage = home.appending(path: "Library/Application Support/\(entry.storage)/User/workspaceStorage")
            let folders = (try? FileManager.default.contentsOfDirectory(at: storage, includingPropertiesForKeys: nil)) ?? []
            return folders.compactMap { folder in
                guard let data = try? Data(contentsOf: folder.appending(path: "workspace.json")),
                      let path = ProjectScanner.vscodeFolder(fromWorkspaceJSON: data) else { return nil }
                // state.vscdb ditulis setiap kali workspace dipakai.
                let date = modificationDate(folder.appending(path: "state.vscdb").path) ?? modificationDate(folder.path) ?? .distantPast
                return .init(path: path, app: entry.storage, date: date)
            }
        }
    }

    private static func modificationDate(_ path: String) -> Date? {
        (try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date
    }
}

// MARK: - Layanan

@Observable
final class ProjectLibrary {
    private(set) var projects: [DevProject] = []
    private(set) var editors: [ProjectEditor] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var pinned: [String] = UserDefaults.standard.stringArray(forKey: Preferences.pinnedProjectsKey) ?? []

    /// Disematkan dulu (urutan sematan), lalu terbaru.
    var ordered: [DevProject] {
        let pins = pinned.compactMap { id in projects.first { $0.id == id } }
        return pins + projects.filter { !pinned.contains($0.id) }
    }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let home = FileManager.default.homeDirectoryForCurrentUser
        projects = await Task.detached(priority: .userInitiated) {
            ProjectScanner.merge(ProjectSources.sightings(home: home), home: home.path)
        }.value
        editors = EditorCatalog.installed()
        hasLoaded = true
    }

    /// Muat ulang kalau data sudah lebih dari semenit (dipanggil saat Quick Capture/menu dibuka).
    func refreshIfStale() {
        guard !isLoading, Date.now.timeIntervalSince(lastLoad) > 60 else { return }
        lastLoad = .now
        Task { await load() }
    }

    @ObservationIgnored private var lastLoad = Date.distantPast

    func togglePin(_ project: DevProject) {
        if let index = pinned.firstIndex(of: project.id) { pinned.remove(at: index) } else { pinned.append(project.id) }
        UserDefaults.standard.set(pinned, forKey: Preferences.pinnedProjectsKey)
    }

    func editor(_ id: String) -> ProjectEditor? { editors.first { $0.id == id } }

    /// Editor bawaan: app yang terakhir membukanya, kalau masih terpasang.
    func defaultEditor(for project: DevProject) -> ProjectEditor? {
        if let last = editor(project.lastApp), project.lastApp != EditorCatalog.xcodeID || project.xcodeFile != nil { return last }
        if project.xcodeFile != nil, project.kind == .ios || project.kind == .swiftPackage, let xcode = editor(EditorCatalog.xcodeID) { return xcode }
        return editors.first { $0.id != EditorCatalog.xcodeID && $0.id != "android-studio" }
    }

    func target(for project: DevProject, editor: ProjectEditor) -> URL? {
        switch editor.id {
        case EditorCatalog.xcodeID:
            return project.xcodeFile ?? (project.kind == .swiftPackage ? project.root.appending(path: "Package.swift") : nil)
        case "android-studio":
            let android = project.root.appending(path: "android")
            return FileManager.default.fileExists(atPath: android.path) ? android : project.root
        default:
            return project.editorFolders[editor.id] ?? project.root
        }
    }

    func open(_ project: DevProject, with editor: ProjectEditor? = nil) {
        guard let editor = editor ?? defaultEditor(for: project), let target = target(for: project, editor: editor) else {
            revealInFinder(project)
            return
        }
        NSWorkspace.shared.open([target], withApplicationAt: editor.appURL, configuration: NSWorkspace.OpenConfiguration())
    }

    func openInTerminal(_ project: DevProject) {
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else { return }
        NSWorkspace.shared.open([project.root], withApplicationAt: terminal, configuration: NSWorkspace.OpenConfiguration())
    }

    func revealInFinder(_ project: DevProject) {
        NSWorkspace.shared.activateFileViewerSelecting([project.root])
    }
}

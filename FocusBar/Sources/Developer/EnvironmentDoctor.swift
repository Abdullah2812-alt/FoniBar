//
//  EnvironmentDoctor.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation
import Observation

nonisolated struct DoctorCheck: Identifiable, Equatable, Sendable {
    /// Urutan dari baik ke buruk, supaya ringkasan bisa mengambil yang terburuk.
    enum Status: Int, Comparable, Sendable {
        case ok, info, warning, problem
        static func < (lhs: Status, rhs: Status) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// Cara memperbaiki: perintah untuk disalin (tidak pernah dijalankan otomatis),
    /// tautan, atau halaman lain di FocusBar.
    enum Fix: Equatable, Sendable {
        case command(String)
        case link(URL)
        case openStorage
    }

    let id: String
    let title: String
    let symbol: String
    var status: Status
    /// Versi atau keterangan singkat, misalnya "27.0 (27A266a)".
    var detail: String
    var problem: String?
    var advice: String?
    var fix: Fix?
}

// MARK: - Pemeriksaan murni (bisa dites tanpa menyentuh sistem)

nonisolated enum DoctorParser {
    static let marker = "@@FOCUSBAR@@"

    /// Skrip untuk shell login interaktif: mencetak variabel yang dibutuhkan, diberi penanda
    /// supaya tidak tercampur dengan teks sambutan dari .zshrc.
    static let environmentScript = ["PATH", "ANDROID_HOME", "ANDROID_SDK_ROOT"]
        .map { "echo \"\(marker)\($0)=$\($0)\"" }
        .joined(separator: "; ")

    static func shellEnvironment(from output: String) -> [String: String] {
        var result: [String: String] = [:]
        for line in output.split(whereSeparator: \.isNewline) {
            guard let range = line.range(of: marker) else { continue }
            let pair = line[range.upperBound...]
            guard let equals = pair.firstIndex(of: "=") else { continue }
            let value = String(pair[pair.index(after: equals)...])
            if !value.isEmpty { result[String(pair[..<equals])] = value }
        }
        return result
    }

    /// PATH dari shell pengguna ditambah lokasi umum, tanpa duplikat, urutan dipertahankan.
    static func searchPath(shellPath: String?, home: String) -> [String] {
        let fallback = ["/opt/homebrew/bin", "/usr/local/bin", "\(home)/.rbenv/shims", "\(home)/.local/bin",
                        "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
        var seen = Set<String>()
        return ((shellPath?.split(separator: ":").map(String.init) ?? []) + fallback)
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    static func version(in text: String) -> String? {
        text.firstMatch(of: /\d+(?:\.\d+)+/).map { String($0.output) }
    }

    static func xcodeBuild(_ text: String) -> (version: String, build: String?)? {
        guard let version = text.firstMatch(of: /Xcode (\d+(?:\.\d+)*)/) else { return nil }
        let build = text.firstMatch(of: /Build version (\w+)/).map { String($0.1) }
        return (String(version.1), build)
    }

    static func swiftVersion(_ text: String) -> String? {
        text.firstMatch(of: /Swift version (\d+(?:\.\d+)*)/).map { String($0.1) }
    }

    /// `flutter --version --machine` mencetak JSON, kadang didahului baris lain.
    static func flutter(_ text: String) -> (version: String, channel: String?, dart: String?)? {
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}"),
              let object = try? JSONSerialization.jsonObject(with: Data(text[start...end].utf8)) as? [String: Any],
              let version = object["frameworkVersion"] as? String else { return nil }
        return (version, object["channel"] as? String, object["dartSdkVersion"] as? String)
    }

    static func rubyManager(for path: String) -> String {
        if path.contains("/.rbenv/") { return "rbenv" }
        if path.contains("/.rvm/") { return "RVM" }
        if path.contains("/.asdf/") { return "asdf" }
        if path.contains("/.rubies/") { return "chruby" }
        if path.contains("/mise/") { return "mise" }
        if path.hasPrefix("/usr/bin/") { return "sistem" }
        if path.contains("homebrew") || path.hasPrefix("/usr/local/") { return "Homebrew" }
        return String(localized: "lainnya")
    }

    // MARK: Evaluasi

    struct XcodeInstall: Equatable, Sendable {
        let path: String
        let version: String
    }

    static func xcodeCheck(installs: [XcodeInstall], selectedPath: String?, versionOutput: String, versionError: String) -> DoctorCheck {
        var check = DoctorCheck(id: "xcode", title: "Xcode", symbol: "hammer", status: .ok, detail: "")
        guard !installs.isEmpty else {
            check.status = .problem
            check.detail = String(localized: "Tidak ditemukan")
            check.problem = String(localized: "Xcode belum terpasang di /Applications.")
            check.advice = String(localized: "Pasang dari App Store atau developer.apple.com.")
            check.fix = .link(URL(string: "macappstore://apps.apple.com/app/id497799835")!)
            return check
        }
        if let build = xcodeBuild(versionOutput) {
            check.detail = build.build.map { "\(build.version) (\($0))" } ?? build.version
        } else {
            check.detail = installs.map(\.version).joined(separator: ", ")
        }
        let names = installs.map { ($0.path as NSString).lastPathComponent }
        if installs.count > 1 {
            check.status = .info
            check.detail += " · \(installs.count) instalasi"
            check.advice = String(localized: "Terpasang: \(names.joined(separator: ", ")). Tiap versi bisa memakan 10 GB lebih.")
        }

        if versionError.localizedCaseInsensitiveContains("license") {
            check.status = .problem
            check.problem = String(localized: "Lisensi Xcode belum disetujui; xcodebuild, git, dan CocoaPods akan gagal.")
            check.advice = String(localized: "Jalankan di Terminal (butuh password admin):")
            check.fix = .command("sudo xcodebuild -license accept")
        } else if let selectedPath, selectedPath.contains("CommandLineTools") {
            check.status = .warning
            check.problem = String(localized: "xcode-select menunjuk ke Command Line Tools, bukan Xcode. xcodebuild dan simctl tidak bisa dipakai.")
            check.advice = String(localized: "Arahkan ke Xcode (butuh password admin):")
            check.fix = .command("sudo xcode-select -s \(installs[0].path)")
        } else if let selectedPath, !installs.contains(where: { selectedPath.hasPrefix($0.path) }) {
            check.status = .warning
            check.problem = String(localized: "xcode-select menunjuk ke \(selectedPath), yang tidak ada di daftar Xcode terpasang.")
            check.fix = .command("sudo xcode-select -s \(installs[0].path)")
        }
        return check
    }

    static func rubyCheck(paths: [String], activeVersion: String?) -> DoctorCheck {
        var check = DoctorCheck(id: "ruby", title: "Ruby", symbol: "diamond", status: .ok, detail: "")
        guard let active = paths.first else {
            check.status = .warning
            check.detail = String(localized: "Tidak ditemukan")
            check.problem = String(localized: "Ruby tidak ditemukan; CocoaPods butuh Ruby.")
            check.fix = .command("brew install ruby")
            return check
        }
        let activeManager = rubyManager(for: active)
        check.detail = [activeVersion, activeManager].compactMap { $0 }.joined(separator: " · ")

        // Satu pengelola bisa muncul dua kali di PATH (shims ganda); hitung yang berbeda saja.
        var managers: [String] = []
        for manager in paths.map(rubyManager(for:)) where manager != "sistem" && !managers.contains(manager) {
            managers.append(manager)
        }
        if activeManager == "sistem" {
            check.status = .warning
            check.problem = String(localized: "Memakai Ruby bawaan macOS, yang sudah lama dan butuh sudo untuk memasang gem.")
            check.advice = String(localized: "Pasang Ruby sendiri lewat Homebrew atau rbenv, lalu pasang ulang CocoaPods.")
            check.fix = .command("brew install ruby")
        } else if managers.count > 1 {
            check.status = .warning
            check.problem = String(localized: "Ada \(managers.count) pengelola Ruby (\(managers.joined(separator: ", "))). Yang aktif \(activeManager). Gem yang dipasang lewat satu tidak terlihat di yang lain, sumber klasik error \"pod: command not found\".")
            check.advice = String(localized: "Pilih satu, lalu hapus yang lain dari ~/.zshrc. Lihat urutannya dengan:")
            check.fix = .command("which -a ruby")
        }
        return check
    }

    static func androidCheck(root: String?, fileExists: (String) -> Bool) -> DoctorCheck {
        var check = DoctorCheck(id: "android", title: "Android SDK", symbol: "apps.iphone", status: .ok, detail: "")
        guard let root, fileExists(root) else {
            check.status = .info
            check.detail = String(localized: "Tidak ditemukan")
            check.advice = String(localized: "Abaikan kalau tidak mengembangkan app Android atau Flutter untuk Android.")
            return check
        }
        check.detail = (root as NSString).abbreviatingWithTildeInPath
        var missing: [String] = []
        if !fileExists("\(root)/platform-tools/adb") { missing.append(String(localized: "Platform-Tools (adb)")) }
        if !fileExists("\(root)/cmdline-tools/latest/bin/sdkmanager") { missing.append("Command-line Tools") }
        if !missing.isEmpty {
            check.status = .warning
            check.problem = String(localized: "Belum ada: \(missing.joined(separator: ", ")). Tanpa Command-line Tools, `flutter doctor --android-licenses` gagal.")
            check.advice = String(localized: "Android Studio → Settings → Languages & Frameworks → Android SDK → tab SDK Tools → centang \(missing.joined(separator: " dan ")) → Apply.")
        }
        return check
    }

    static func diskCheck(freeBytes: Int64) -> DoctorCheck {
        let gigabytes = Double(freeBytes) / 1_000_000_000
        var check = DoctorCheck(id: "disk", title: String(localized: "Ruang disk"), symbol: "internaldrive", status: .ok,
                                detail: String(localized: "\(Int(gigabytes)) GB kosong"))
        if gigabytes < 15 {
            check.status = .problem
            check.problem = String(localized: "Ruang hampir habis; build Xcode dan update simulator bisa gagal di tengah jalan.")
        } else if gigabytes < 40 {
            check.status = .warning
            check.problem = String(localized: "Ruang mulai sempit untuk Xcode (DerivedData dan runtime simulator cepat membesar).")
        }
        if check.status != .ok {
            check.advice = String(localized: "Bersihkan cache Xcode yang aman dihapus.")
            check.fix = .openStorage
        }
        return check
    }

    static func toolCheck(
        id: String, title: String, symbol: String,
        path: String?, version: String?,
        required: Bool, install: DoctorCheck.Fix?, missingAdvice: String
    ) -> DoctorCheck {
        guard let path else {
            return DoctorCheck(id: id, title: title, symbol: symbol,
                               status: required ? .problem : .info, detail: String(localized: "Tidak terpasang"),
                               problem: required ? String(localized: "\(title) tidak ditemukan di PATH.") : nil,
                               advice: missingAdvice, fix: install)
        }
        let location = ((path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath
        return DoctorCheck(id: id, title: title, symbol: symbol, status: .ok,
                           detail: [version, location].compactMap { $0 }.joined(separator: " · "))
    }
}

// MARK: - Menjalankan pemeriksaan di Mac ini

/// Lingkungan seperti yang dilihat Terminal: app GUI tidak mewarisi PATH dari .zshrc,
/// jadi PATH diambil dari shell login interaktif pengguna.
nonisolated struct DoctorProbe: Sendable {
    let environment: [String: String]
    let path: [String]
    let home: String

    static func resolve() async -> DoctorProbe {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var environment = ProcessInfo.processInfo.environment
        let shell = environment["SHELL"].flatMap { $0.isEmpty ? nil : $0 } ?? "/bin/zsh"
        let result = await Shell.run(shell, ["-l", "-i", "-c", DoctorParser.environmentScript], timeout: 8)
        let found = DoctorParser.shellEnvironment(from: result.text)

        let path = DoctorParser.searchPath(shellPath: found["PATH"], home: home)
        environment["PATH"] = path.joined(separator: ":")
        for key in ["ANDROID_HOME", "ANDROID_SDK_ROOT"] { environment[key] = found[key] }
        // CocoaPods mengeluh soal encoding kalau LANG kosong (umum di app GUI).
        if environment["LANG"] == nil { environment["LANG"] = "en_US.UTF-8" }
        return DoctorProbe(environment: environment, path: path, home: home)
    }

    func whichAll(_ name: String) -> [String] {
        path.map { "\($0)/\(name)" }.filter { FileManager.default.isExecutableFile(atPath: $0) }
    }

    func which(_ name: String) -> String? { whichAll(name).first }

    /// Teks stdout (atau stderr kalau stdout kosong); nil kalau tool tidak ada.
    func output(_ name: String, _ arguments: [String], timeout: TimeInterval = 15) async -> String? {
        guard let executable = which(name) else { return nil }
        let result = await Shell.run(executable, arguments, environment: environment, timeout: timeout)
        return result.text.isEmpty ? result.error : result.text
    }
}

nonisolated enum DoctorChecks {
    static func all(_ probe: DoctorProbe) async -> [DoctorCheck] {
        // Urutan tampilan; dijalankan bersamaan karena flutter bisa butuh beberapa detik.
        let order = ["xcode", "swift", "git", "brew", "ruby", "pods", "flutter", "node", "android", "disk"]
        let results = await withTaskGroup(of: DoctorCheck.self) { group in
            group.addTask { await xcode(probe) }
            group.addTask { await swift(probe) }
            group.addTask { await git(probe) }
            group.addTask { await homebrew(probe) }
            group.addTask { await ruby(probe) }
            group.addTask { await cocoapods(probe) }
            group.addTask { await flutter(probe) }
            group.addTask { await node(probe) }
            group.addTask { android(probe) }
            group.addTask { disk() }
            var checks: [DoctorCheck] = []
            for await check in group { checks.append(check) }
            return checks
        }
        return results.sorted { (order.firstIndex(of: $0.id) ?? 99) < (order.firstIndex(of: $1.id) ?? 99) }
    }

    static func xcodeInstalls() -> [DoctorParser.XcodeInstall] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let folders = [URL(filePath: "/Applications"), home.appending(path: "Applications")]
        return folders.flatMap { folder -> [DoctorParser.XcodeInstall] in
            let apps = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            return apps.filter { $0.pathExtension == "app" }.compactMap { app in
                // Bundle ID, bukan nama: "Xcodes.app" (pengelola versi) bukan Xcode.
                guard let bundle = Bundle(url: app), bundle.bundleIdentifier == "com.apple.dt.Xcode" else { return nil }
                let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
                return .init(path: app.path, version: version)
            }
        }
        .sorted { $0.version.compare($1.version, options: .numeric) == .orderedDescending }
    }

    static func xcode(_ probe: DoctorProbe) async -> DoctorCheck {
        let selected = await Shell.run("/usr/bin/xcode-select", ["-p"], timeout: 5)
        let version = await Shell.run("/usr/bin/xcodebuild", ["-version"], environment: probe.environment, timeout: 15)
        return DoctorParser.xcodeCheck(
            installs: xcodeInstalls(),
            selectedPath: selected.succeeded ? selected.text : nil,
            versionOutput: version.text,
            versionError: version.error
        )
    }

    static func swift(_ probe: DoctorProbe) async -> DoctorCheck {
        let text = await probe.output("swift", ["--version"])
        return DoctorParser.toolCheck(id: "swift", title: "Swift", symbol: "swift",
                                      path: probe.which("swift"), version: text.flatMap(DoctorParser.swiftVersion),
                                      required: true, install: .command("xcode-select --install"),
                                      missingAdvice: String(localized: "Pasang Xcode atau Command Line Tools."))
    }

    static func git(_ probe: DoctorProbe) async -> DoctorCheck {
        let text = await probe.output("git", ["--version"])
        return DoctorParser.toolCheck(id: "git", title: "Git", symbol: "arrow.triangle.branch",
                                      path: probe.which("git"), version: text.flatMap(DoctorParser.version(in:)),
                                      required: true, install: .command("xcode-select --install"),
                                      missingAdvice: String(localized: "Git ikut terpasang bersama Command Line Tools."))
    }

    static func homebrew(_ probe: DoctorProbe) async -> DoctorCheck {
        let text = await probe.output("brew", ["--version"])
        return DoctorParser.toolCheck(id: "brew", title: "Homebrew", symbol: "mug",
                                      path: probe.which("brew"), version: text.flatMap(DoctorParser.version(in:)),
                                      required: false, install: .link(URL(string: "https://brew.sh")!),
                                      missingAdvice: String(localized: "Opsional, tapi cara termudah memasang Ruby, CocoaPods, dan tool lain."))
    }

    static func ruby(_ probe: DoctorProbe) async -> DoctorCheck {
        let text = await probe.output("ruby", ["--version"])
        return DoctorParser.rubyCheck(paths: probe.whichAll("ruby"), activeVersion: text.flatMap(DoctorParser.version(in:)))
    }

    static func cocoapods(_ probe: DoctorProbe) async -> DoctorCheck {
        let text = await probe.output("pod", ["--version"], timeout: 20)
        return DoctorParser.toolCheck(id: "pods", title: "CocoaPods", symbol: "shippingbox",
                                      path: probe.which("pod"), version: text.flatMap(DoctorParser.version(in:)),
                                      required: false, install: .command("brew install cocoapods"),
                                      missingAdvice: String(localized: "Dibutuhkan project yang memakai Podfile (termasuk Flutter iOS dengan plugin)."))
    }

    static func flutter(_ probe: DoctorProbe) async -> DoctorCheck {
        let text = await probe.output("flutter", ["--version", "--machine"], timeout: 45)
        let info = text.flatMap(DoctorParser.flutter)
        let version = info.map { info in
            [info.version, info.channel, info.dart.map { "Dart \($0)" }].compactMap { $0 }.joined(separator: " · ")
        }
        var check = DoctorParser.toolCheck(id: "flutter", title: "Flutter", symbol: "bird",
                                           path: probe.which("flutter"), version: version,
                                           required: false, install: .link(URL(string: "https://docs.flutter.dev/get-started/install/macos")!),
                                           missingAdvice: String(localized: "Abaikan kalau tidak memakai Flutter."))
        if check.status == .ok {
            check.advice = String(localized: "Untuk pemeriksaan lengkap Flutter (lisensi Android, Chrome, dll.):")
            check.fix = .command("flutter doctor -v")
        }
        return check
    }

    static func node(_ probe: DoctorProbe) async -> DoctorCheck {
        let text = await probe.output("node", ["--version"])
        return DoctorParser.toolCheck(id: "node", title: "Node.js", symbol: "curlybraces",
                                      path: probe.which("node"), version: text.flatMap(DoctorParser.version(in:)),
                                      required: false, install: .command("brew install node"),
                                      missingAdvice: String(localized: "Abaikan kalau tidak memakai React Native atau web."))
    }

    static func android(_ probe: DoctorProbe) -> DoctorCheck {
        let root = probe.environment["ANDROID_HOME"] ?? probe.environment["ANDROID_SDK_ROOT"]
            ?? "\(probe.home)/Library/Android/sdk"
        return DoctorParser.androidCheck(root: root) { FileManager.default.fileExists(atPath: $0) }
    }

    static func disk() -> DoctorCheck {
        let values = try? URL(filePath: "/").resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        return DoctorParser.diskCheck(freeBytes: values?.volumeAvailableCapacityForImportantUsage ?? 0)
    }
}

@Observable
final class EnvironmentDoctor {
    private(set) var checks: [DoctorCheck] = []
    private(set) var isRunning = false
    private(set) var lastRun: Date?

    var worst: DoctorCheck.Status { checks.map(\.status).max() ?? .ok }
    var attentionCount: Int { checks.filter { $0.status >= .warning }.count }

    func run() async {
        guard !isRunning else { return }
        isRunning = true
        defer { isRunning = false }
        let probe = await DoctorProbe.resolve()
        checks = await DoctorChecks.all(probe)
        lastRun = .now
    }
}

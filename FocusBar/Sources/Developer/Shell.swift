//
//  Shell.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Foundation

nonisolated struct ShellResult: Sendable {
    let status: Int32
    let output: Data
    let error: String

    var succeeded: Bool { status == 0 }
    var text: String { String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) }
}

/// Menjalankan program command line (terutama `xcrun simctl`) di luar main thread.
nonisolated enum Shell {
    static func xcrun(_ arguments: [String], input: Data? = nil) async -> ShellResult {
        await run("/usr/bin/xcrun", arguments, input: input)
    }

    /// `environment` nil = mewarisi environment FocusBar. `timeout` menghentikan
    /// proses yang macet (misalnya shell interaktif yang menunggu sesuatu).
    static func run(
        _ executable: String,
        _ arguments: [String],
        input: Data? = nil,
        environment: [String: String]? = nil,
        timeout: TimeInterval? = nil
    ) async -> ShellResult {
        await Task.detached(priority: .userInitiated) {
            runBlocking(executable, arguments, input: input, environment: environment, timeout: timeout)
        }.value
    }

    private static func runBlocking(
        _ executable: String,
        _ arguments: [String],
        input: Data?,
        environment: [String: String]?,
        timeout: TimeInterval?
    ) -> ShellResult {
        let process = Process()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        if let environment { process.environment = environment }

        let output = Pipe()
        let error = Pipe()
        process.standardOutput = output
        process.standardError = error
        let inputPipe = input.map { _ in Pipe() }
        // Tanpa input, beri /dev/null: shell interaktif jangan sampai menunggu keyboard.
        process.standardInput = inputPipe ?? FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return ShellResult(status: -1, output: Data(), error: error.localizedDescription)
        }

        if let timeout {
            let box = ProcessBox(process)
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                if box.process.isRunning { box.process.terminate() }
            }
        }

        if let inputPipe, let input {
            inputPipe.fileHandleForWriting.write(input)
            try? inputPipe.fileHandleForWriting.close()
        }

        // stdout dan stderr dibaca bersamaan: kalau salah satu buffer pipe penuh
        // sementara kita menunggu yang lain, proses akan macet (deadlock).
        let errorBox = DataBox()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            errorBox.data = error.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        let outputData = output.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()

        return ShellResult(
            status: process.terminationStatus,
            output: outputData,
            error: String(decoding: errorBox.data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

/// Process bukan Sendable; aman karena hanya dibaca untuk `isRunning`/`terminate()`.
private nonisolated final class ProcessBox: @unchecked Sendable {
    let process: Process
    init(_ process: Process) { self.process = process }
}

/// Wadah kecil untuk data dari thread lain; aman karena dibaca setelah `group.wait()`.
private nonisolated final class DataBox: @unchecked Sendable {
    var data = Data()
}

nonisolated enum DirectorySize {
    /// Total ukuran di disk (allocated size), sama seperti yang dilaporkan Finder.
    static func of(_ url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else { return 0 }

        var total: Int64 = 0
        while let file = enumerator.nextObject() as? URL {
            guard let values = try? file.resourceValues(forKeys: keys),
                  values.isRegularFile == true else { continue }
            total += Int64(values.totalFileAllocatedSize ?? 0)
        }
        return total
    }
}

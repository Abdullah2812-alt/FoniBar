//
//  AudioActivity.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import AppKit
import CoreAudio

/// Mendeteksi app mana yang sedang mengeluarkan suara, lewat daftar "process object"
/// Core Audio (macOS 14.2+). Hanya membaca status, tidak merekam audio, jadi tidak butuh izin.
nonisolated enum AudioActivity {
    /// Bundle ID app yang sedang bersuara, tidak termasuk FocusBar sendiri (suara latar).
    static func playingApps() -> Set<String> {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        var result = Set<String>()
        for object in processObjects() where isRunningOutput(object) {
            let pid: pid_t = property(object, kAudioProcessPropertyPID, default: 0)
            guard pid > 0 else { continue }
            // Audio Safari/Chrome keluar dari proses helper (com.apple.WebKit.GPU,
            // Chrome Helper); cari app yang "bertanggung jawab" atas proses itu.
            let owner = responsiblePID(pid)
            guard owner != ownPID, pid != ownPID,
                  let bundleID = NSRunningApplication(processIdentifier: owner)?.bundleIdentifier
            else { continue }
            result.insert(bundleID)
        }
        return result
    }

    private static func processObjects() -> [AudioObjectID] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &objects) == noErr else { return [] }
        return objects
    }

    private static func isRunningOutput(_ object: AudioObjectID) -> Bool {
        let running: UInt32 = property(object, kAudioProcessPropertyIsRunningOutput, default: 0)
        return running != 0
    }

    private static func property<T: BitwiseCopyable>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, default value: T) -> T {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var result = value
        var size = UInt32(MemoryLayout<T>.size)
        return AudioObjectGetPropertyData(object, &address, 0, nil, &size, &result) == noErr ? result : value
    }

    private static func responsiblePID(_ pid: pid_t) -> pid_t {
        let owner = responsibility_get_pid_responsible_for_pid(pid)
        return owner > 0 ? owner : pid
    }
}

/// Fungsi libsystem yang dipakai Activity Monitor untuk mengelompokkan proses helper.
/// Tidak ada di header publik, tapi diekspor dan stabil sejak macOS 10.14.
@_silgen_name("responsibility_get_pid_responsible_for_pid")
private nonisolated func responsibility_get_pid_responsible_for_pid(_ pid: pid_t) -> pid_t

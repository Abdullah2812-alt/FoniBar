//
//  GlobalHotKey.swift
//  FocusBar
//
//  Created by Yanda on 26/12/26.
//

import Carbon.HIToolbox

/// Carbon `RegisterEventHotKey`: API lama, tapi cara resmi yang tidak butuh izin Accessibility.
final class GlobalHotKey {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    fileprivate let action: () -> Void

    init(keyCode: UInt32, modifiers: UInt32, action: @escaping () -> Void) {
        self.action = action

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), hotKeyHandler, 1, &eventType, selfPointer, &handlerRef)

        let hotKeyID = EventHotKeyID(signature: OSType(0x4642_4152), id: 1) // 'FBAR'
        RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    isolated deinit {
        if let hotKeyRef { UnregisterEventHotKey(hotKeyRef) }
        if let handlerRef { RemoveEventHandler(handlerRef) }
    }
}

/// Callback C tidak boleh menangkap konteks, jadi objeknya dikirim lewat `userData`.
private nonisolated func hotKeyHandler(
    _ handler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData else { return OSStatus(eventNotHandledErr) }
    let address = Int(bitPattern: userData)
    // Event Carbon untuk application target selalu datang di main thread.
    MainActor.assumeIsolated {
        guard let pointer = UnsafeMutableRawPointer(bitPattern: address) else { return }
        Unmanaged<GlobalHotKey>.fromOpaque(pointer).takeUnretainedValue().action()
    }
    return noErr
}

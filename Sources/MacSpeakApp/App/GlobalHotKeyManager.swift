import Carbon
import Foundation
import MacSpeakCore

private final class CarbonHotKeyHandles: @unchecked Sendable {
    var dictationRef: EventHotKeyRef?
    var readClipboardRef: EventHotKeyRef?
    var eventHandlerRef: EventHandlerRef?

    deinit {
        if let dictationRef { UnregisterEventHotKey(dictationRef) }
        if let readClipboardRef { UnregisterEventHotKey(readClipboardRef) }
        if let eventHandlerRef { RemoveEventHandler(eventHandlerRef) }
    }
}

/// Registers global shortcuts using Carbon (`RegisterEventHotKey`), working natively without Accessibility permissions.
@MainActor
final class GlobalHotKeyManager {
    private let handles = CarbonHotKeyHandles()
    private let onToggleDictation: @MainActor () -> Void
    private let onReadClipboard: @MainActor () -> Void

    private static let signature: OSType = 0x4D53504B // "MSPK"
    private static let dictationID: UInt32 = 1
    private static let readClipboardID: UInt32 = 2

    init(
        onToggleDictation: @escaping @MainActor () -> Void,
        onReadClipboard: @escaping @MainActor () -> Void
    ) {
        self.onToggleDictation = onToggleDictation
        self.onReadClipboard = onReadClipboard
    }

    func apply(enabled: Bool, dictation: HotKeyShortcut, readClipboard: HotKeyShortcut) {
        unregister()
        guard enabled else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, eventRef, userData in
            guard let eventRef, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr, hotKeyID.signature == GlobalHotKeyManager.signature else {
                return OSStatus(eventNotHandledErr)
            }

            let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            let id = hotKeyID.id
            Task { @MainActor in
                if id == GlobalHotKeyManager.dictationID {
                    manager.onToggleDictation()
                } else if id == GlobalHotKeyManager.readClipboardID {
                    manager.onReadClipboard()
                }
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            userData,
            &handles.eventHandlerRef
        )

        let dictID = EventHotKeyID(signature: Self.signature, id: Self.dictationID)
        RegisterEventHotKey(
            dictation.keyCode,
            dictation.modifiers,
            dictID,
            GetApplicationEventTarget(),
            0,
            &handles.dictationRef
        )

        let ttsID = EventHotKeyID(signature: Self.signature, id: Self.readClipboardID)
        RegisterEventHotKey(
            readClipboard.keyCode,
            readClipboard.modifiers,
            ttsID,
            GetApplicationEventTarget(),
            0,
            &handles.readClipboardRef
        )
    }

    func unregister() {
        if let dictationRef = handles.dictationRef {
            UnregisterEventHotKey(dictationRef)
            handles.dictationRef = nil
        }
        if let readClipboardRef = handles.readClipboardRef {
            UnregisterEventHotKey(readClipboardRef)
            handles.readClipboardRef = nil
        }
        if let eventHandlerRef = handles.eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            handles.eventHandlerRef = nil
        }
    }
}

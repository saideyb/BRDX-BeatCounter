import Foundation
import Carbon.HIToolbox
import AppKit

/// Thin wrapper around Carbon's RegisterEventHotKey so we can listen for a
/// keystroke even while another app (e.g. FL Studio) is focused. Does NOT need
/// Accessibility permission — Carbon hotkeys register at the WindowServer level.
final class GlobalHotKey {
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 0
    private static var eventHandlerRef: EventHandlerRef?

    private var hotKeyRef: EventHotKeyRef?
    private let id: UInt32

    /// keyCode: Carbon virtual key code (e.g. `kVK_ANSI_N`).
    /// modifiers: Carbon modifier bitmask (cmdKey | optionKey | …).
    init?(keyCode: UInt32, modifiers: UInt32, handler: @escaping () -> Void) {
        Self.nextID += 1
        self.id = Self.nextID
        Self.handlers[id] = handler

        Self.ensureEventHandler()

        var hotKeyID = EventHotKeyID(signature: OSType(0x42524458) /* "BRDX" */, id: id)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetEventDispatcherTarget(), 0, &ref)
        guard status == noErr, let ref = ref else {
            AppLog.error("GlobalHotKey: RegisterEventHotKey failed with status \(status). Another app may already own this shortcut.")
            Self.handlers.removeValue(forKey: id)
            return nil
        }
        self.hotKeyRef = ref
        AppLog.info("GlobalHotKey: registered id=\(id) keyCode=\(keyCode) modifiers=0x\(String(modifiers, radix: 16))")
    }

    deinit {
        if let ref = hotKeyRef { UnregisterEventHotKey(ref) }
        Self.handlers.removeValue(forKey: id)
    }

    private static func ensureEventHandler() {
        guard eventHandlerRef == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { (_, eventRef, _) -> OSStatus in
            guard let eventRef = eventRef else { return noErr }
            var hkID = EventHotKeyID()
            GetEventParameter(eventRef,
                              EventParamName(kEventParamDirectObject),
                              EventParamType(typeEventHotKeyID),
                              nil,
                              MemoryLayout<EventHotKeyID>.size,
                              nil, &hkID)
            if let fn = GlobalHotKey.handlers[hkID.id] {
                DispatchQueue.main.async { fn() }
            }
            return noErr
        }, 1, &spec, nil, &eventHandlerRef)
    }
}

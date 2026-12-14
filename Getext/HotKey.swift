import AppKit
import Carbon.HIToolbox

/// Global keyboard shortcut via Carbon's RegisterEventHotKey.
/// Unlike NSEvent global monitors this needs no Accessibility permission and consumes the keystroke.
final class HotKey {
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var handlerInstalled = false

    private var ref: EventHotKeyRef?
    private let id: UInt32

    init?(keyCode: UInt32, modifiers: UInt32, handler: @escaping () -> Void) {
        HotKey.installHandlerIfNeeded()
        id = HotKey.nextID
        HotKey.nextID += 1

        let hotKeyID = EventHotKeyID(signature: OSType(0x4754_5854) /* 'GTXT' */, id: id)
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, ref != nil else { return nil }
        HotKey.handlers[id] = handler
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
        HotKey.handlers[id] = nil
    }

    private static func installHandlerIfNeeded() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            if let handler = HotKey.handlers[hotKeyID.id] {
                DispatchQueue.main.async(execute: handler)
            }
            return noErr
        }, 1, &eventType, nil, nil)
    }
}

/// The shortcuts offered in Settings. ⇧⌘3/4/5 are left alone: macOS owns them.
enum CaptureShortcut: String, CaseIterable, Identifiable {
    case shiftCmd2, optShiftCmd2, ctrlShiftCmdT, optCmdT

    var id: String { rawValue }

    var label: String {
        switch self {
        case .shiftCmd2: return "⇧⌘2"
        case .optShiftCmd2: return "⌥⇧⌘2"
        case .ctrlShiftCmdT: return "⌃⇧⌘T"
        case .optCmdT: return "⌥⌘T"
        }
    }

    var keyCode: UInt32 {
        switch self {
        case .shiftCmd2, .optShiftCmd2: return UInt32(kVK_ANSI_2)
        case .ctrlShiftCmdT, .optCmdT: return UInt32(kVK_ANSI_T)
        }
    }

    var carbonModifiers: UInt32 {
        switch self {
        case .shiftCmd2: return UInt32(shiftKey | cmdKey)
        case .optShiftCmd2: return UInt32(optionKey | shiftKey | cmdKey)
        case .ctrlShiftCmdT: return UInt32(controlKey | shiftKey | cmdKey)
        case .optCmdT: return UInt32(optionKey | cmdKey)
        }
    }

    static let storageKey = "captureShortcut"
    static let `default` = CaptureShortcut.shiftCmd2

    static var current: CaptureShortcut {
        UserDefaults.standard.string(forKey: storageKey).flatMap(CaptureShortcut.init) ?? .default
    }
}

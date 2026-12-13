import AppKit
import Carbon.HIToolbox

/// A copy of the general pasteboard's contents, so Lahza can borrow the pasteboard
/// for a copy or paste and then put the user's clipboard back.
@MainActor
struct PasteboardSnapshot {
    private let items: [[NSPasteboard.PasteboardType: Data]]

    init(of pasteboard: NSPasteboard = .general) {
        items = (pasteboard.pasteboardItems ?? []).map { item in
            var contents: [NSPasteboard.PasteboardType: Data] = [:]
            for type in item.types {
                contents[type] = item.data(forType: type)
            }
            return contents
        }
    }

    func restore(to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        let restored = items.map { contents in
            let item = NSPasteboardItem()
            for (type, data) in contents {
                item.setData(data, forType: type)
            }
            return item
        }
        pasteboard.writeObjects(restored)
    }
}

/// Synthesizes key presses in the frontmost app. Requires Accessibility permission.
@MainActor
enum KeyPress {
    static func copy() {
        post(keyCode: CGKeyCode(kVK_ANSI_C), flags: .maskCommand)
    }

    static func paste() {
        post(keyCode: CGKeyCode(kVK_ANSI_V), flags: .maskCommand)
    }

    private static func post(keyCode: CGKeyCode, flags: CGEventFlags) {
        // A private source keeps modifiers the user is still holding (from Lahza's own
        // shortcut) out of the synthesized event.
        let source = CGEventSource(stateID: .privateState)
        for keyDown in [true, false] {
            let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: keyDown)
            event?.flags = flags
            event?.post(tap: .cgAnnotatedSessionEventTap)
        }
    }
}

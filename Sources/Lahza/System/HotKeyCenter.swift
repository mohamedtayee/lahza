import AppKit
import Carbon.HIToolbox

/// A global keyboard shortcut.
struct Shortcut: Equatable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    /// Human-readable form, e.g. "⌥⇧Space".
    var display: String

    static let askAboutSelection = Shortcut(
        keyCode: UInt32(kVK_Space), carbonModifiers: UInt32(optionKey | shiftKey), display: "⌥⇧Space")
    static let captureRegion = Shortcut(
        keyCode: UInt32(kVK_ANSI_S), carbonModifiers: UInt32(optionKey | shiftKey), display: "⌥⇧S")
}

/// Registers system-wide hot keys.
///
/// Carbon's hot key API is the only one that works without Accessibility permission
/// and that swallows the key press so it never reaches the frontmost app.
@MainActor
final class HotKeyCenter {
    private static let signature: OSType = 0x4F52_4254  // "ORBT"

    private var handlers: [UInt32: () -> Void] = [:]
    private var eventHandler: EventHandlerRef?

    /// - Returns: `false` if the shortcut could not be registered, usually because another app owns it.
    @discardableResult
    func register(_ shortcut: Shortcut, handler: @escaping () -> Void) -> Bool {
        installEventHandlerIfNeeded()

        let id = UInt32(handlers.count + 1)
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            EventHotKeyID(signature: Self.signature, id: id),
            GetApplicationEventTarget(),
            0,
            &reference
        )
        guard status == noErr else { return false }

        handlers[id] = handler
        return true
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandler == nil else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }

                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr else { return status }

                let id = hotKeyID.id
                let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
                // Carbon delivers application events on the main thread.
                MainActor.assumeIsolated {
                    center.handlers[id]?()
                }
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )
    }
}

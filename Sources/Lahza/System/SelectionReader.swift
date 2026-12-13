import AppKit
import ApplicationServices

/// A text selection in another app.
struct TextSelection: Equatable {
    var text: String
    /// Where the selection is on screen, in AppKit coordinates. `nil` when the app doesn't say.
    var bounds: CGRect?
}

/// Reads and replaces the text selected in the frontmost app.
@MainActor
enum SelectionReader {
    /// The selection as reported by the Accessibility API. Instant and side-effect free,
    /// but some apps (many Electron apps, for example) don't report their selection this way.
    static func selectionViaAccessibility() -> TextSelection? {
        let systemWide = AXUIElementCreateSystemWide()
        // Never let an unresponsive app stall Lahza.
        AXUIElementSetMessagingTimeout(systemWide, 0.25)

        guard
            let focused = attribute(kAXFocusedUIElementAttribute, of: systemWide),
            CFGetTypeID(focused) == AXUIElementGetTypeID()
        else { return nil }
        let element = focused as! AXUIElement  // Checked against the type ID above.

        guard let text = (attribute(kAXSelectedTextAttribute, of: element) as? String)?.nonBlank else {
            return nil
        }
        return TextSelection(text: text, bounds: selectionBounds(in: element))
    }

    /// The selection, falling back to a synthesized ⌘C when the Accessibility API has
    /// nothing. The user's clipboard is restored afterwards.
    static func selection() async -> TextSelection? {
        if let selection = selectionViaAccessibility() {
            return selection
        }
        return await selectedTextViaCopy().map { TextSelection(text: $0, bounds: nil) }
    }

    /// Replaces the selection in the frontmost app by pasting `text` over it.
    static func replaceSelection(with text: String) async {
        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot(of: pasteboard)

        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        KeyPress.paste()

        // Give the target app time to read the pasteboard before handing it back.
        try? await Task.sleep(for: .milliseconds(400))
        snapshot.restore(to: pasteboard)
    }

    private static func selectedTextViaCopy() async -> String? {
        let pasteboard = NSPasteboard.general
        let snapshot = PasteboardSnapshot(of: pasteboard)
        let changeCount = pasteboard.changeCount

        KeyPress.copy()

        // The copy lands asynchronously; poll briefly for the pasteboard to change.
        for _ in 0..<20 {
            try? await Task.sleep(for: .milliseconds(15))
            if pasteboard.changeCount != changeCount { break }
        }
        guard pasteboard.changeCount != changeCount else { return nil }

        let text = pasteboard.string(forType: .string)
        snapshot.restore(to: pasteboard)
        return text?.nonBlank
    }
}

extension SelectionReader {
    /// The on-screen rectangle of the selection, if the app exposes it. Native text views
    /// answer for a character range; browsers answer for a text marker range.
    private static func selectionBounds(in element: AXUIElement) -> CGRect? {
        let queries = [
            (range: kAXSelectedTextRangeAttribute, bounds: kAXBoundsForRangeParameterizedAttribute),
            (range: "AXSelectedTextMarkerRange", bounds: "AXBoundsForTextMarkerRange"),
        ]
        for query in queries {
            guard let range = attribute(query.range, of: element) else { continue }

            var value: CFTypeRef?
            guard
                AXUIElementCopyParameterizedAttributeValue(element, query.bounds as CFString, range, &value) == .success,
                let value, CFGetTypeID(value) == AXValueGetTypeID()
            else { continue }

            var rect = CGRect.zero
            guard AXValueGetValue(value as! AXValue, .cgRect, &rect), rect.width > 1, rect.height > 1 else {
                continue
            }
            return convertFromAccessibility(rect)
        }
        return nil
    }

    private static func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    /// Accessibility measures from the top-left corner of the primary display; AppKit from its bottom-left.
    private static func convertFromAccessibility(_ rect: CGRect) -> CGRect? {
        guard let primaryHeight = NSScreen.screens.first?.frame.height else { return nil }
        return CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

extension String {
    /// `nil` when the string has no visible characters.
    fileprivate var nonBlank: String? {
        trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : self
    }
}

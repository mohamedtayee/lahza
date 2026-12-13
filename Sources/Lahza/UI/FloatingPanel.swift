import AppKit
import SwiftUI

/// A borderless panel that floats above other apps and can take keyboard focus
/// without activating Lahza, so the app the user is working in stays frontmost.
final class FloatingPanel: NSPanel {
    /// Return `true` to consume the key press.
    var onKeyDown: ((NSEvent) -> Bool)?
    var onCancel: (() -> Void)?

    init(contentRect: NSRect = .zero) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .popUpMenu
        isOpaque = false
        backgroundColor = .clear
        // Content draws its own shadow; a window shadow would lag behind animated shapes.
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    }

    override var canBecomeKey: Bool { true }

    override func keyDown(with event: NSEvent) {
        if onKeyDown?(event) != true {
            super.keyDown(with: event)
        }
    }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

/// A hosting view that responds to the very first click, even while its panel isn't key.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The system's frosted-glass background, blurring whatever is behind the window.
/// SwiftUI's own materials only blend with content inside the same window.
struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .active
        view.material = material
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
    }
}

extension NSRect {
    /// Moves the rectangle the minimum distance needed to fit inside `bounds`.
    func clamped(to bounds: NSRect) -> NSRect {
        var rect = self
        rect.origin.x = min(max(rect.minX, bounds.minX), bounds.maxX - rect.width)
        rect.origin.y = min(max(rect.minY, bounds.minY), bounds.maxY - rect.height)
        return rect
    }
}

extension NSScreen {
    /// The screen containing `point`, falling back to the main screen.
    static func containing(_ point: NSPoint) -> NSScreen? {
        screens.first { $0.frame.contains(point) } ?? main
    }
}

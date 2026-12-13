import AppKit

/// Lets the user drag out a rectangle on any screen, like the system screenshot tool.
@MainActor
final class RegionSelector {
    private var panels: [NSPanel] = []
    private var continuation: CheckedContinuation<CGRect?, Never>?

    /// - Returns: The selected rectangle in AppKit screen coordinates, or `nil` if the user cancelled.
    func select() async -> CGRect? {
        guard continuation == nil else { return nil }
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            showOverlays()
        }
    }

    private func showOverlays() {
        let pointer = NSEvent.mouseLocation
        for screen in NSScreen.screens {
            let view = RegionSelectionView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.onFinish = { [weak self] rect in self?.finish(with: rect) }

            let panel = OverlayPanel(covering: screen)
            panel.contentView = view
            panel.orderFrontRegardless()
            if screen.frame.contains(pointer) {
                panel.makeKey()
                panel.makeFirstResponder(view)
            }
            panels.append(panel)
        }
    }

    private func finish(with rect: CGRect?) {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        continuation?.resume(returning: rect)
        continuation = nil
    }
}

/// A transparent, full-screen panel that takes keyboard focus without activating Lahza,
/// so the app underneath keeps its state while the user drags.
private final class OverlayPanel: NSPanel {
    init(covering screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        level = .screenSaver
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        setFrame(screen.frame, display: false)
    }

    override var canBecomeKey: Bool { true }
}

private final class RegionSelectionView: NSView {
    /// Called once with the selection in screen coordinates, or `nil` on cancel.
    var onFinish: ((CGRect?) -> Void)?

    private static let minimumSize: CGFloat = 8

    private var dragOrigin: NSPoint?
    private var selection: NSRect?

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func mouseDown(with event: NSEvent) {
        dragOrigin = convert(event.locationInWindow, from: nil)
        selection = nil
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let dragOrigin else { return }
        let point = convert(event.locationInWindow, from: nil)
        selection = NSRect(
            x: min(dragOrigin.x, point.x),
            y: min(dragOrigin.y, point.y),
            width: abs(point.x - dragOrigin.x),
            height: abs(point.y - dragOrigin.y)
        ).intersection(bounds)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard
            let selection, let window,
            selection.width >= Self.minimumSize, selection.height >= Self.minimumSize
        else {
            onFinish?(nil)
            return
        }
        onFinish?(window.convertToScreen(convert(selection, to: nil)))
    }

    override func rightMouseDown(with event: NSEvent) {
        onFinish?(nil)
    }

    override func cancelOperation(_ sender: Any?) {
        onFinish?(nil)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.3).setFill()
        bounds.fill()

        guard let selection else { return }

        // Punch the selection out of the dimming layer.
        NSColor.clear.setFill()
        selection.fill(using: .copy)

        let border = NSBezierPath(rect: selection.insetBy(dx: -0.75, dy: -0.75))
        border.lineWidth = 1.5
        NSColor(Theme.accent).setStroke()
        border.stroke()

        drawSizeLabel(for: selection)
    }

    private func drawSizeLabel(for selection: NSRect) {
        let label = "\(Int(selection.width)) × \(Int(selection.height))" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor.white,
        ]
        let size = label.size(withAttributes: attributes)
        let padding = NSSize(width: 6, height: 3)
        var frame = NSRect(
            x: selection.minX,
            y: selection.minY - size.height - 2 * padding.height - 6,
            width: size.width + 2 * padding.width,
            height: size.height + 2 * padding.height
        )
        // Keep the label on screen when the selection touches the bottom edge.
        if frame.minY < bounds.minY {
            frame.origin.y = selection.minY + 6
        }

        NSColor(Theme.accent).setFill()
        NSBezierPath(roundedRect: frame, xRadius: 5, yRadius: 5).fill()
        label.draw(at: NSPoint(x: frame.minX + padding.width, y: frame.minY + padding.height), withAttributes: attributes)
    }
}

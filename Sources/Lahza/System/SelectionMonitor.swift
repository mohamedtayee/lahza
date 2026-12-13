import AppKit

/// Watches for the user finishing a text selection with the mouse in any app.
///
/// A drag or a double-click is treated as a likely selection; the Accessibility API then
/// confirms whether text is actually selected. This never touches the clipboard.
@MainActor
final class SelectionMonitor {
    /// Called with the selection and the pointer location (in screen coordinates).
    var onSelection: ((TextSelection, NSPoint) -> Void)?
    /// Consulted on every mouse-up, so the monitor follows the user's setting live.
    var isEnabled: () -> Bool = { true }

    private static let minimumDragDistance: CGFloat = 6

    private var monitor: Any?
    private var mouseDownLocation: NSPoint = .zero
    private var pendingCheck: Task<Void, Never>?

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] event in
            // AppKit calls global monitors on the main thread.
            MainActor.assumeIsolated {
                self?.handle(event)
            }
        }
    }

    private func handle(_ event: NSEvent) {
        switch event.type {
        case .leftMouseDown:
            pendingCheck?.cancel()
            mouseDownLocation = NSEvent.mouseLocation
        case .leftMouseUp:
            let location = NSEvent.mouseLocation
            let dragged =
                hypot(location.x - mouseDownLocation.x, location.y - mouseDownLocation.y)
                >= Self.minimumDragDistance
            guard dragged || event.clickCount >= 2 else { return }
            guard isEnabled(), Permissions.hasAccessibility else { return }
            checkForSelection(at: location)
        default:
            break
        }
    }

    private func checkForSelection(at location: NSPoint) {
        pendingCheck?.cancel()
        pendingCheck = Task { [weak self] in
            // Let the app finish updating its selection.
            try? await Task.sleep(for: .milliseconds(120))
            guard !Task.isCancelled, let selection = SelectionReader.selectionViaAccessibility() else { return }
            self?.onSelection?(selection, location)
        }
    }
}

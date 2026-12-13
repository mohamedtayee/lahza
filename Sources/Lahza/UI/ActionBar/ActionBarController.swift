import AppKit
import Carbon.HIToolbox
import LahzaCore
import SwiftUI

/// Shows the action bar in a floating panel next to the selection and reports the chosen action.
@MainActor
final class ActionBarController {
    /// Called with the chosen action, the content it applies to, and the point (in screen
    /// coordinates) where the result should appear: the top-left corner of the free space
    /// below the selection and the bar.
    var onSelect: ((Action, CapturedContent, NSPoint) -> Void)?

    /// How long the bar waits to be used before it goes away on its own.
    private static let idleTimeout: Duration = .seconds(4)

    private let model = ActionBarModel()
    private let panel = FloatingPanel()
    private var content: CapturedContent?
    private var resultAnchor: NSPoint = .zero
    private var dismissMonitor: Any?
    private var idleTimer: Task<Void, Never>?
    private var isPointerInside = false

    init() {
        panel.contentView = FirstMouseHostingView(rootView: ActionBarView(model: model))

        model.onSelect = { [weak self] action in self?.select(action) }
        model.onHover = { [weak self] hovering in
            self?.isPointerInside = hovering
            if !hovering { self?.restartIdleTimer() }
        }

        panel.onCancel = { [weak self] in self?.dismiss() }
        panel.onKeyDown = { [weak self] event in self?.handleKeyDown(event) ?? false }

        // Switching apps leaves the bar without a target. Losing key status is not a
        // reliable signal for this: a non-activating panel can lose it on its own.
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
        }
    }

    /// Shows the bar next to the selection.
    /// - Parameters:
    ///   - selectionBounds: Where the selected text or captured region is, if known.
    ///   - pointer: The pointer location, used to keep the bar close at hand.
    ///   - takesKeyboardFocus: Pass `true` when the user asked for the bar with a shortcut,
    ///     so number keys and Esc work. When the bar appears on its own it must not take
    ///     focus away from the app the user is working in.
    func present(
        for content: CapturedContent,
        selectionBounds: CGRect?,
        pointer: NSPoint,
        takesKeyboardFocus: Bool
    ) {
        dismiss()
        guard let screen = NSScreen.containing(pointer) else { return }

        self.content = content
        model.actions = Action.available(for: content)

        let placement = BarPlacement(
            barSize: ActionBarView.barSize(itemCount: model.actions.count),
            selection: selectionBounds,
            pointer: pointer,
            screen: screen.visibleFrame.insetBy(dx: 8, dy: 8)
        )
        model.labelSide = placement.side

        // The result goes under the selection, or under the bar when the bar is already there.
        let selectionBottom = selectionBounds?.minY ?? pointer.y - BarPlacement.pointerClearance
        let top = placement.side == .below ? placement.frame.minY : selectionBottom
        resultAnchor = NSPoint(x: placement.frame.minX, y: top - BarPlacement.gap)

        let margin = ActionBarView.margin
        panel.setFrame(placement.frame.insetBy(dx: -margin.width, dy: -margin.height), display: true)
        panel.orderFrontRegardless()
        if takesKeyboardFocus {
            panel.makeKey()
        }
        // Flip on the next run loop turn so the appear animation starts from the hidden state.
        DispatchQueue.main.async { [weak self] in self?.model.isShown = true }

        // Anything that moves the user's attention or the content makes the bar stale.
        dismissMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .scrollWheel, .keyDown]
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.dismiss() }
        }
        restartIdleTimer()
    }

    func dismiss() {
        idleTimer?.cancel()
        if let dismissMonitor {
            NSEvent.removeMonitor(dismissMonitor)
            self.dismissMonitor = nil
        }
        model.isShown = false
        model.highlightedIndex = nil
        content = nil
        panel.orderOut(nil)
    }

    #if DEBUG
        /// Highlights an action as if the pointer were over it.
        func highlightItem(at index: Int) {
            model.highlightedIndex = index
        }
    #endif

    private func select(_ action: Action) {
        guard let content else { return }
        let anchor = resultAnchor
        dismiss()
        onSelect?(action, content, anchor)
    }

    private func handleKeyDown(_ event: NSEvent) -> Bool {
        if event.keyCode == UInt16(kVK_Escape) {
            dismiss()
            return true
        }
        // Number keys pick an action by its position, starting from the left.
        if let digit = event.charactersIgnoringModifiers.flatMap(Int.init),
            model.actions.indices.contains(digit - 1)
        {
            select(model.actions[digit - 1])
            return true
        }
        return false
    }

    private func restartIdleTimer() {
        idleTimer?.cancel()
        guard content != nil else { return }
        idleTimer = Task { [weak self] in
            try? await Task.sleep(for: Self.idleTimeout)
            guard !Task.isCancelled, let self, !self.isPointerInside else { return }
            self.dismiss()
        }
    }
}

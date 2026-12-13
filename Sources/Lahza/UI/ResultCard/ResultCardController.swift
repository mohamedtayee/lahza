import AppKit
import LahzaCore
import SwiftUI

/// Shows a result card in a floating panel and keeps the panel sized to its content.
@MainActor
final class ResultCardController {
    var onOpenSettings: (() -> Void)?

    private let settings: AppSettings
    private let panel = FloatingPanel()
    private var model: ResultCardModel?

    init(settings: AppSettings) {
        self.settings = settings
        panel.isMovableByWindowBackground = true
        panel.onCancel = { [weak self] in self?.close() }
    }

    /// Runs `action` on `content` and shows the result in a card.
    /// - Parameter topLeft: Where the card's top-left corner goes, in screen coordinates.
    ///   The card moves as needed to stay on screen.
    func present(_ action: Action, for content: CapturedContent, topLeft: NSPoint) {
        show(action, for: content, topLeft: topLeft).start()
    }

    #if DEBUG
        /// Shows a finished card with canned text instead of calling the API.
        func presentSample(_ action: Action, for content: CapturedContent, topLeft: NSPoint, text: String) {
            show(action, for: content, topLeft: topLeft).showSample(text)
        }
    #endif

    private func show(_ action: Action, for content: CapturedContent, topLeft: NSPoint) -> ResultCardModel {
        close()

        let model = ResultCardModel(action: action, content: content, settings: settings)
        model.onClose = { [weak self] in self?.close() }
        model.onOpenSettings = { [weak self] in
            self?.close()
            self?.onOpenSettings?()
        }
        model.onReplace = { [weak self] text in
            // Close first so keyboard focus returns to the app that owns the selection.
            self?.close()
            Task { await SelectionReader.replaceSelection(with: text) }
        }
        model.onHeightChange = { [weak self] height in self?.resize(toHeight: height) }
        self.model = model

        panel.contentView = FirstMouseHostingView(rootView: ResultCardView(model: model))
        panel.setFrame(initialFrame(topLeft: topLeft), display: true)
        panel.makeKeyAndOrderFront(nil)
        return model
    }

    func close() {
        model?.cancel()
        model = nil
        panel.orderOut(nil)
    }

    private func initialFrame(topLeft: NSPoint) -> NSRect {
        // The panel is larger than the card by the transparent shadow margin on every side.
        let margin = ResultCardView.shadowMargin
        let size = NSSize(width: ResultCardView.width + 2 * margin, height: 120 + 2 * margin)
        let frame = NSRect(
            x: topLeft.x - margin,
            y: topLeft.y + margin - size.height,
            width: size.width,
            height: size.height
        )
        return clamped(frame)
    }

    /// Grows or shrinks the panel while keeping its top edge where it is.
    private func resize(toHeight height: CGFloat) {
        guard panel.isVisible, abs(panel.frame.height - height) > 0.5 else { return }
        var frame = panel.frame
        frame.origin.y = frame.maxY - height
        frame.size.height = height
        panel.setFrame(clamped(frame), display: true)
    }

    private func clamped(_ frame: NSRect) -> NSRect {
        guard let screen = NSScreen.containing(NSPoint(x: frame.midX, y: frame.midY)) else { return frame }
        // The shadow margin is transparent, so it may extend past the visible area.
        let margin = ResultCardView.shadowMargin - 8
        return frame.clamped(to: screen.visibleFrame.insetBy(dx: -margin, dy: -margin))
    }
}

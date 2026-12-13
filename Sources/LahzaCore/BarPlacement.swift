import CoreGraphics
import Foundation

/// Decides where the action bar goes: next to the selection, close to the pointer, and
/// never on top of the selected content. Coordinates are AppKit's (y grows upward).
public struct BarPlacement: Sendable, Equatable {
    /// Where the bar ended up relative to the selection.
    public enum Side: Sendable, Equatable {
        case above
        case below
    }

    public var frame: CGRect
    public var side: Side

    /// Space left between the bar and the selection.
    public static let gap: CGFloat = 8
    /// How far above the pointer the bar sits when the selection's position is unknown,
    /// roughly clearing the line of text the pointer is on.
    public static let pointerClearance: CGFloat = 18

    /// - Parameters:
    ///   - barSize: The size of the bar.
    ///   - selection: The selection's rectangle, or `nil` when the app doesn't report one.
    ///   - pointer: Where the pointer is; the bar stays horizontally near it.
    ///   - screen: The area the bar must stay inside.
    public init(barSize: CGSize, selection: CGRect?, pointer: CGPoint, screen: CGRect) {
        // Without a known rectangle, treat the pointer's line of text as the selection.
        let target =
            selection
            ?? CGRect(
                x: pointer.x, y: pointer.y - Self.pointerClearance, width: 0, height: 2 * Self.pointerClearance)

        let yAbove = target.maxY + Self.gap
        let yBelow = target.minY - Self.gap - barSize.height
        let fitsAbove = yAbove + barSize.height <= screen.maxY
        let fitsBelow = yBelow >= screen.minY

        // Prefer the edge of the selection the pointer is nearer to, so a selection dragged
        // downward gets the bar under its last line. Ties go above.
        let prefersAbove = abs(pointer.y - target.maxY) <= abs(pointer.y - target.minY)
        let side: Side =
            if prefersAbove { fitsAbove || !fitsBelow ? .above : .below } else { fitsBelow || !fitsAbove ? .below : .above }

        let x = min(max(pointer.x, target.minX), target.maxX) - barSize.width / 2
        var frame = CGRect(origin: CGPoint(x: x, y: side == .above ? yAbove : yBelow), size: barSize)
        frame.origin.x = min(max(frame.minX, screen.minX), screen.maxX - frame.width)
        frame.origin.y = min(max(frame.minY, screen.minY), screen.maxY - frame.height)

        self.frame = frame
        self.side = side
    }
}

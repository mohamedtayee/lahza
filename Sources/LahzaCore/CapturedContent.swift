import Foundation

/// What the user pointed Lahza at: a text selection or a screenshot of a screen region.
public enum CapturedContent: Sendable, Equatable {
    case text(String)
    case image(pngData: Data)

    public var isText: Bool {
        if case .text = self { true } else { false }
    }
}

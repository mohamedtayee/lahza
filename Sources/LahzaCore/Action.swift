import Foundation

/// Something Lahza can do with captured content. Each action is one button in the action bar.
public enum Action: String, CaseIterable, Identifiable, Sendable {
    case explain
    case translate
    case rewrite
    case reply
    case extractText
    case ask

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .explain: "Explain"
        case .translate: "Translate"
        case .rewrite: "Rewrite"
        case .reply: "Reply"
        case .extractText: "Extract text"
        case .ask: "Ask"
        }
    }

    /// SF Symbol name.
    public var symbolName: String {
        switch self {
        case .explain: "lightbulb.fill"
        case .translate: "character.bubble.fill"
        case .rewrite: "wand.and.stars"
        case .reply: "arrowshape.turn.up.left.fill"
        case .extractText: "text.viewfinder"
        case .ask: "bubble.left.fill"
        }
    }

    /// Whether the result is meant to take the place of the selected text.
    public var producesReplacement: Bool {
        self == .rewrite || self == .translate
    }

    /// Whether the result is written in the language the user chose, rather than in the
    /// language of the selection or of the user's own input.
    public var usesResultLanguage: Bool {
        self == .explain || self == .translate
    }

    /// Whether the user is asked to type something before the request is sent:
    /// their question for ``ask``, what they want to say for ``reply``.
    public var takesInput: Bool {
        self == .ask || self == .reply
    }

    /// Whether the request can be sent with the input left empty.
    public var allowsEmptyInput: Bool {
        self == .reply
    }

    /// Whether the result can be adjusted with a ``Refinement``.
    public var supportsRefinement: Bool {
        self == .rewrite || self == .reply
    }

    /// The actions offered for a given kind of content, in the order they appear in the action bar.
    public static func available(for content: CapturedContent) -> [Action] {
        switch content {
        case .text: [.explain, .translate, .rewrite, .reply, .ask]
        case .image: [.explain, .translate, .extractText, .reply, .ask]
        }
    }
}

/// A one-tap adjustment applied to a finished result.
public enum Refinement: String, CaseIterable, Identifiable, Sendable {
    case shorter
    case formal
    case friendly

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .shorter: "Shorter"
        case .formal: "Formal"
        case .friendly: "Friendly"
        }
    }

    public var symbolName: String {
        switch self {
        case .shorter: "arrow.down.right.and.arrow.up.left"
        case .formal: "briefcase"
        case .friendly: "face.smiling"
        }
    }

    var instruction: String {
        switch self {
        case .shorter: "Make this text shorter without losing its point."
        case .formal: "Rewrite this text in a more formal, professional tone."
        case .friendly: "Rewrite this text in a warmer, friendlier tone."
        }
    }
}

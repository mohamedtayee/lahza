import Foundation

/// A language Lahza can write explanations and translations in.
///
/// The raw value is the English name, which is what goes into the prompt and what is stored
/// in the user's settings.
public enum Language: String, CaseIterable, Identifiable, Sendable {
    case english = "English"
    case arabic = "Arabic"
    case french = "French"
    case spanish = "Spanish"
    case german = "German"
    case italian = "Italian"
    case portuguese = "Portuguese"
    case turkish = "Turkish"
    case russian = "Russian"
    case hindi = "Hindi"
    case urdu = "Urdu"
    case chinese = "Chinese"
    case japanese = "Japanese"
    case korean = "Korean"

    public var id: String { rawValue }

    /// The English name, e.g. "Arabic".
    public var name: String { rawValue }

    /// The name as its own speakers write it, e.g. "العربية".
    public var nativeName: String {
        switch self {
        case .english: "English"
        case .arabic: "العربية"
        case .french: "Français"
        case .spanish: "Español"
        case .german: "Deutsch"
        case .italian: "Italiano"
        case .portuguese: "Português"
        case .turkish: "Türkçe"
        case .russian: "Русский"
        case .hindi: "हिन्दी"
        case .urdu: "اردو"
        case .chinese: "中文"
        case .japanese: "日本語"
        case .korean: "한국어"
        }
    }

    /// Finds a language by its English name, ignoring case and surrounding whitespace.
    public init?(name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let match = Self.allCases.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            return nil
        }
        self = match
    }

    /// How a language name is shown in a menu: "Arabic · العربية". Names that aren't in the
    /// list, which older versions let the user type freely, are shown as they are.
    public static func menuTitle(for name: String) -> String {
        guard let language = Language(name: name), language.nativeName != language.name else { return name }
        return "\(language.name) · \(language.nativeName)"
    }

    /// The names to offer in a menu. `current` is kept as a choice even when it isn't in the list.
    public static func menuNames(including current: String) -> [String] {
        let names = allCases.map(\.name)
        let current = current.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !current.isEmpty, Language(name: current) == nil else { return names }
        return names + [current]
    }
}

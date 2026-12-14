import AppKit
import LahzaCore
import SwiftUI

/// Whether Lahza follows the system's light or dark appearance or always uses one of them.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// `nil` follows the system.
    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

/// The user's preferences. Everything lives in `UserDefaults` except the API key,
/// which is kept in the keychain.
@MainActor
@Observable
final class AppSettings {
    private enum Key {
        static let provider = "provider"
        /// The model chosen for a provider. Anthropic keeps the key from before there were others.
        static func model(for provider: Provider) -> String {
            provider == .anthropic ? "model" : "model.\(provider.rawValue)"
        }
        static let userLanguage = "userLanguage"
        static let showsBarOnSelection = "showsBarOnSelection"
        static let appearance = "appearance"
    }

    var appearance: AppearanceMode {
        didSet {
            defaults.set(appearance.rawValue, forKey: Key.appearance)
            applyAppearance()
        }
    }

    /// Whose API requests go to. Each provider remembers its own model and has its own key.
    var provider: Provider {
        didSet {
            defaults.set(provider.rawValue, forKey: Key.provider)
            model = Self.storedModel(for: provider, in: defaults)
        }
    }

    /// The model used for requests. Always one of ``provider``'s models.
    var model: Model {
        didSet { defaults.set(model.rawValue, forKey: Key.model(for: model.provider)) }
    }

    /// The language explanations and translations are written in, as an English name.
    var userLanguage: String {
        didSet { defaults.set(userLanguage, forKey: Key.userLanguage) }
    }

    /// Whether the action bar appears on its own after selecting text with the mouse.
    var showsBarOnSelection: Bool {
        didSet { defaults.set(showsBarOnSelection, forKey: Key.showsBarOnSelection) }
    }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let provider = defaults.string(forKey: Key.provider).flatMap(Provider.init(rawValue:)) ?? .anthropic
        self.provider = provider
        model = Self.storedModel(for: provider, in: defaults)
        // Older versions took this as free text, so match it to a known language where possible.
        let storedLanguage = defaults.string(forKey: Key.userLanguage)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let language = storedLanguage.flatMap { $0.isEmpty ? nil : $0 } ?? Self.systemLanguageName
        userLanguage = Language(name: language)?.name ?? language
        showsBarOnSelection = defaults.object(forKey: Key.showsBarOnSelection) as? Bool ?? true
        appearance = defaults.string(forKey: Key.appearance).flatMap(AppearanceMode.init(rawValue:)) ?? .system
    }

    /// Applies the chosen appearance to every Lahza window. Call once the app has launched.
    func applyAppearance() {
        NSApplication.shared.appearance = appearance.appearance
    }

    /// The key for the current provider, or `nil` when none has been saved yet.
    var apiKey: String? {
        guard let key = KeychainStore.readAPIKey(for: provider), !key.isEmpty else { return nil }
        return key
    }

    private static func storedModel(for provider: Provider, in defaults: UserDefaults) -> Model {
        let stored = defaults.string(forKey: Key.model(for: provider)).flatMap(Model.init(rawValue:))
        guard let stored, stored.provider == provider else { return provider.defaultModel }
        return stored
    }

    /// The system language as an English name, e.g. "Arabic".
    private static var systemLanguageName: String {
        let code = Locale.current.language.languageCode?.identifier ?? "en"
        return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English"
    }
}

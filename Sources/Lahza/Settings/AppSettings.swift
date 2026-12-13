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
        static let model = "model"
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

    var model: Model {
        didSet { defaults.set(model.rawValue, forKey: Key.model) }
    }

    /// The language the user reads, as an English name. Explanations and translations use it.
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
        model = defaults.string(forKey: Key.model).flatMap(Model.init(rawValue:)) ?? .default
        userLanguage = defaults.string(forKey: Key.userLanguage) ?? Self.systemLanguageName
        showsBarOnSelection = defaults.object(forKey: Key.showsBarOnSelection) as? Bool ?? true
        appearance = defaults.string(forKey: Key.appearance).flatMap(AppearanceMode.init(rawValue:)) ?? .system
    }

    /// Applies the chosen appearance to every Lahza window. Call once the app has launched.
    func applyAppearance() {
        NSApplication.shared.appearance = appearance.appearance
    }

    /// `nil` when no key has been saved yet.
    var apiKey: String? {
        guard let key = KeychainStore.readAPIKey(), !key.isEmpty else { return nil }
        return key
    }

    /// The system language as an English name, e.g. "Arabic".
    private static var systemLanguageName: String {
        let code = Locale.current.language.languageCode?.identifier ?? "en"
        return Locale(identifier: "en").localizedString(forLanguageCode: code) ?? "English"
    }
}

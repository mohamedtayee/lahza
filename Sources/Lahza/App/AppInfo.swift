import Foundation

/// What the About section shows: the app's version and who makes it.
enum AppInfo {
    static let name = "Lahza"

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }

    enum Author {
        static let name = "Mohamed Tayea"
        static let email = "mohamedtayee3@gmail.com"
        /// `nil` hides the LinkedIn row.
        static let linkedIn = URL(string: "https://www.linkedin.com/in/mohamed-tayee")

        static var emailURL: URL? { URL(string: "mailto:\(email)") }
    }
}

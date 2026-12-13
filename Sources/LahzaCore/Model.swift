import Foundation

/// The Claude models Lahza can talk to.
public enum Model: String, CaseIterable, Identifiable, Sendable {
    case opus = "claude-opus-5-5"
    case sonnet = "claude-sonnet-5-5"
    case haiku = "claude-haiku-5-5"

    public static let `default`: Model = .opus

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .opus: "Claude Opus 5.5"
        case .sonnet: "Claude Sonnet 5.5"
        case .haiku: "Claude Haiku 5.5"
        }
    }

    public var summary: String {
        switch self {
        case .opus: "Most capable"
        case .sonnet: "Balanced"
        case .haiku: "Fastest and cheapest"
        }
    }

    /// Whether the API can re-run a declined request on another model inside the same call.
    var supportsServerFallback: Bool {
        switch self {
        case .opus, .sonnet: true
        case .haiku: false
        }
    }
}

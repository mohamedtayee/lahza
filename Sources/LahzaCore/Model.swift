import Foundation

/// The models Lahza can talk to. The raw value is the model's API identifier.
public enum Model: String, CaseIterable, Identifiable, Sendable {
    case opus = "claude-opus-5-5"
    case sonnet = "claude-sonnet-5-5"
    case haiku = "claude-haiku-5-5"
    case gptAstra = "gpt-6.3-astra"
    case gptSol = "gpt-6.2-sol"
    case gptLuna = "gpt-6-luna"

    public static let `default`: Model = Provider.anthropic.defaultModel

    public var id: String { rawValue }

    public var provider: Provider {
        switch self {
        case .opus, .sonnet, .haiku: .anthropic
        case .gptAstra, .gptSol, .gptLuna: .openAI
        }
    }

    public var displayName: String {
        switch self {
        case .opus: "Claude Opus 5.5"
        case .sonnet: "Claude Sonnet 5.5"
        case .haiku: "Claude Haiku 5.5"
        case .gptAstra: "GPT-6.3 Astra"
        case .gptSol: "GPT-6.2 Sol"
        case .gptLuna: "GPT-6 Luna"
        }
    }

    public var summary: String {
        switch self {
        case .opus, .gptAstra: "Most capable"
        case .sonnet, .gptSol: "Balanced"
        case .haiku, .gptLuna: "Fastest and cheapest"
        }
    }

    /// Whether the API can re-run a declined request on another model inside the same call.
    var supportsServerFallback: Bool {
        switch self {
        case .opus, .sonnet: true
        case .haiku, .gptAstra, .gptSol, .gptLuna: false
        }
    }
}

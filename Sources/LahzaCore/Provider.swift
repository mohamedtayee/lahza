import Foundation

/// A company whose API Lahza can send requests to, with the user's own key.
public enum Provider: String, CaseIterable, Identifiable, Sendable {
    case anthropic
    case openAI = "openai"

    public var id: String { rawValue }

    /// The name of the assistant, as users know it.
    public var displayName: String {
        switch self {
        case .anthropic: "Claude"
        case .openAI: "ChatGPT"
        }
    }

    /// The company the selection is sent to.
    public var company: String {
        switch self {
        case .anthropic: "Anthropic"
        case .openAI: "OpenAI"
        }
    }

    /// What the start of a key looks like, shown as the key field's placeholder.
    public var keyPlaceholder: String {
        switch self {
        case .anthropic: "sk-ant-…"
        case .openAI: "sk-…"
        }
    }

    /// Where the user creates a key.
    public var keysURL: URL {
        switch self {
        case .anthropic: URL(string: "https://console.anthropic.com/settings/keys")!
        case .openAI: URL(string: "https://platform.openai.com/api-keys")!
        }
    }

    public var models: [Model] {
        Model.allCases.filter { $0.provider == self }
    }

    public var defaultModel: Model {
        switch self {
        case .anthropic: .opus
        case .openAI: .gptSol
        }
    }

    /// A streaming client for one of this provider's models.
    public func client(apiKey: String, model: Model, session: URLSession = .shared) -> any TextStreaming {
        switch self {
        case .anthropic: AnthropicClient(apiKey: apiKey, model: model, session: session)
        case .openAI: OpenAIClient(apiKey: apiKey, model: model, session: session)
        }
    }
}

/// Something that can answer a ``Prompt`` with streamed text.
public protocol TextStreaming: Sendable {
    /// Sends the prompt and yields the response text as it is generated.
    /// Cancelling the consuming task cancels the request.
    func stream(_ prompt: Prompt) -> AsyncThrowingStream<String, Error>
}

/// Why a request to a provider failed, in words meant for the user.
public enum RequestError: LocalizedError, Equatable {
    case invalidAPIKey
    case rateLimited
    case overloaded
    case refused
    case api(status: Int, message: String)
    case stream(message: String)

    public var errorDescription: String? {
        switch self {
        case .invalidAPIKey: "Your API key was rejected. Check it in Settings."
        case .rateLimited: "You've hit your rate limit. Wait a moment, then try again."
        case .overloaded: "The service is overloaded right now. Try again in a moment."
        case .refused: "The model declined this request."
        case .api(_, let message), .stream(let message): message
        }
    }

    /// Reads the error body of a failed response and turns it into a ``RequestError``.
    static func from(status: Int, body: URLSession.AsyncBytes) async throws -> RequestError {
        var data = Data()
        for try await byte in body.prefix(64 * 1024) {
            data.append(byte)
        }
        let message = (try? JSONDecoder().decode(APIErrorBody.self, from: data))?.error.message

        switch status {
        case 401: return .invalidAPIKey
        case 429: return .rateLimited
        case 503, 529: return .overloaded
        default: return .api(status: status, message: message ?? "The request failed (HTTP \(status)).")
        }
    }
}

import Foundation

/// A minimal streaming client for the Anthropic Messages API.
///
/// Anthropic ships no Swift SDK, so this talks to the HTTP API directly.
public struct AnthropicClient: TextStreaming {
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    private static let apiVersion = "2026-10-21"
    private static let fallbackBeta = "server-side-fallback-2026-07-01"
    private static let maxTokens = 16_000

    private let apiKey: String
    private let model: Model
    private let session: URLSession

    public init(apiKey: String, model: Model, session: URLSession = .shared) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
    }

    public func stream(_ prompt: Prompt) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let (bytes, response) = try await session.bytes(for: makeRequest(for: prompt))
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard (200..<300).contains(status) else {
                        throw try await RequestError.from(status: status, body: bytes)
                    }

                    for try await line in bytes.lines {
                        switch StreamEvent.parse(line: line) {
                        case .text(let text):
                            continuation.yield(text)
                        case .stopped(let reason) where reason == "refusal":
                            throw RequestError.refused
                        case .error(let message):
                            throw RequestError.stream(message: message)
                        case .stopped, .ignored:
                            break
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func makeRequest(for prompt: Prompt) throws -> URLRequest {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(Self.apiVersion, forHTTPHeaderField: "anthropic-version")
        if model.supportsServerFallback {
            request.setValue(Self.fallbackBeta, forHTTPHeaderField: "anthropic-beta")
        }
        request.httpBody = try JSONEncoder().encode(
            RequestBody(
                model: model.rawValue,
                maxTokens: Self.maxTokens,
                stream: true,
                system: prompt.system,
                messages: [.init(role: "user", content: prompt.content)],
                // Lahza's tasks are short and the user is waiting, so favor a fast answer.
                outputConfig: .init(effort: "low"),
                fallbacks: model.supportsServerFallback ? "default" : nil
            )
        )
        return request
    }
}

private struct RequestBody: Encodable {
    struct Message: Encodable {
        let role: String
        let content: [ContentBlock]
    }

    struct OutputConfig: Encodable {
        let effort: String
    }

    let model: String
    let maxTokens: Int
    let stream: Bool
    let system: String
    let messages: [Message]
    let outputConfig: OutputConfig
    let fallbacks: String?

    enum CodingKeys: String, CodingKey {
        case model, stream, system, messages, fallbacks
        case maxTokens = "max_tokens"
        case outputConfig = "output_config"
    }
}

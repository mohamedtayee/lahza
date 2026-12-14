import Foundation

/// A minimal streaming client for the OpenAI Chat Completions API.
///
/// Like ``AnthropicClient``, it talks to the HTTP API directly so Lahza has no dependencies.
public struct OpenAIClient: TextStreaming {
    private static let endpoint = URL(string: "https://api.openai.com/v1/chat/completions")!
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
                        switch StreamEvent.parseChatCompletion(line: line) {
                        case .text(let text):
                            continuation.yield(text)
                        case .stopped(let reason) where reason == "content_filter":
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
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(
            RequestBody(
                model: model.rawValue,
                maxCompletionTokens: Self.maxTokens,
                stream: true,
                // Lahza's tasks are short and the user is waiting, so favor a fast answer.
                reasoningEffort: "low",
                messages: [
                    .init(role: "developer", content: [.text(prompt.system)]),
                    .init(role: "user", content: prompt.content.map(Part.init)),
                ]
            )
        )
        return request
    }
}

private struct RequestBody: Encodable {
    struct Message: Encodable {
        let role: String
        let content: [Part]
    }

    let model: String
    let maxCompletionTokens: Int
    let stream: Bool
    let reasoningEffort: String
    let messages: [Message]

    enum CodingKeys: String, CodingKey {
        case model, stream, messages
        case maxCompletionTokens = "max_completion_tokens"
        case reasoningEffort = "reasoning_effort"
    }
}

/// One part of a message's content, in the Chat Completions wire format.
private enum Part: Encodable {
    case text(String)
    case imageURL(String)

    init(_ block: ContentBlock) {
        switch block {
        case .text(let text):
            self = .text(text)
        case .image(let pngData):
            self = .imageURL("data:image/png;base64,\(pngData.base64EncodedString())")
        }
    }

    private enum CodingKeys: String, CodingKey {
        case type, text
        case imageURL = "image_url"
    }

    private struct ImageURL: Encodable {
        let url: String
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .imageURL(let url):
            try container.encode("image_url", forKey: .type)
            try container.encode(ImageURL(url: url), forKey: .imageURL)
        }
    }
}

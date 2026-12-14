import Foundation

/// The parts of a provider's event stream that Lahza acts on.
enum StreamEvent: Equatable {
    case text(String)
    case stopped(reason: String)
    case error(message: String)
    case ignored

    /// Parses one line of the Anthropic Messages API event stream. Only `data:` lines carry a payload;
    /// the event name is repeated inside it, so every other line is ignored.
    static func parse(line: String) -> StreamEvent {
        guard line.hasPrefix("data:") else { return .ignored }
        let payload = line.dropFirst("data:".count).trimmingCharacters(in: .whitespaces)
        guard let event = try? JSONDecoder().decode(Payload.self, from: Data(payload.utf8)) else {
            return .ignored
        }

        switch event.type {
        case "content_block_delta":
            if event.delta?.type == "text_delta", let text = event.delta?.text {
                return .text(text)
            }
            return .ignored
        case "message_delta":
            if let reason = event.delta?.stopReason {
                return .stopped(reason: reason)
            }
            return .ignored
        case "error":
            return .error(message: event.error?.message ?? "The request failed.")
        default:
            return .ignored
        }
    }

    /// Parses one line of the OpenAI Chat Completions event stream. Text arrives in
    /// `choices[0].delta.content`, and the stream ends with a literal `[DONE]`.
    static func parseChatCompletion(line: String) -> StreamEvent {
        guard line.hasPrefix("data:") else { return .ignored }
        let payload = line.dropFirst("data:".count).trimmingCharacters(in: .whitespaces)
        guard let chunk = try? JSONDecoder().decode(ChatCompletionChunk.self, from: Data(payload.utf8)) else {
            return .ignored
        }

        if let error = chunk.error {
            return .error(message: error.message)
        }
        guard let choice = chunk.choices?.first else { return .ignored }
        if let text = choice.delta?.content, !text.isEmpty {
            return .text(text)
        }
        if let reason = choice.finishReason {
            return .stopped(reason: reason)
        }
        return .ignored
    }

    private struct ChatCompletionChunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable {
                let content: String?
            }

            let delta: Delta?
            let finishReason: String?

            enum CodingKeys: String, CodingKey {
                case delta
                case finishReason = "finish_reason"
            }
        }

        let choices: [Choice]?
        let error: APIErrorBody.Detail?
    }

    private struct Payload: Decodable {
        let type: String
        let delta: Delta?
        let error: APIErrorBody.Detail?
    }

    private struct Delta: Decodable {
        let type: String?
        let text: String?
        let stopReason: String?

        enum CodingKeys: String, CodingKey {
            case type, text
            case stopReason = "stop_reason"
        }
    }
}

/// The JSON body both APIs return alongside a non-2xx status.
struct APIErrorBody: Decodable {
    struct Detail: Decodable {
        let type: String?
        let message: String
    }

    let error: Detail
}

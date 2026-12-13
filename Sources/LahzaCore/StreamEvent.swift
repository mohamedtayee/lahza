import Foundation

/// The parts of the Messages API event stream that Lahza acts on.
enum StreamEvent: Equatable {
    case text(String)
    case stopped(reason: String)
    case error(message: String)
    case ignored

    /// Parses one line of a server-sent event stream. Only `data:` lines carry a payload;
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

/// The JSON body the API returns alongside a non-2xx status.
struct APIErrorBody: Decodable {
    struct Detail: Decodable {
        let type: String?
        let message: String
    }

    let error: Detail
}

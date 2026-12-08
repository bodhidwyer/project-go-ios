import Foundation

/// Any JSON value. Assistant replies are kept as raw content blocks and
/// sent back unchanged on the next turn, which the API asks for.
enum JSONValue: Codable, Equatable, Sendable {
    case string(String), number(Double), bool(Bool), null
    case array([JSONValue]), object([String: JSONValue])

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Double.self) { self = .number(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else { self = .object(try c.decode([String: JSONValue].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .bool(let v): try c.encode(v)
        case .null: try c.encodeNil()
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }

    subscript(key: String) -> JSONValue? {
        if case .object(let dict) = self { dict[key] } else { nil }
    }

    var stringValue: String? {
        if case .string(let v) = self { v } else { nil }
    }
}

/// Talks to the Claude Messages API over plain HTTPS. There's no official
/// Swift SDK, so this is the documented raw HTTP shape.
struct CoachClient: Sendable {
    enum Failure: Error, Equatable {
        case badKey, rateLimited, overloaded, refused, network, unexpected(Int)
    }

    struct Reply: Sendable {
        let text: String
        /// The assistant's content blocks exactly as returned.
        let content: JSONValue
    }

    static let model = "claude-opus-5-5"
    private static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    let apiKey: String
    var session: URLSession = .shared

    /// - Parameter messages: alternating user and assistant turns, each a
    ///   `{"role": ..., "content": ...}` object.
    func send(system: String, messages: [JSONValue]) async throws -> Reply {
        var request = URLRequest(url: Self.endpoint, timeoutInterval: 90)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        // If the main model declines, the API retries on a fallback model.
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")

        let body: JSONValue = .object([
            "model": .string(Self.model),
            "max_tokens": .number(2_000),
            "system": .string(system),
            "messages": .array(messages),
            // Chat replies don't need deep reasoning; low effort keeps them quick.
            "output_config": .object(["effort": .string("low")]),
            "fallbacks": .string("default"),
        ])
        request.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw Failure.network
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200: break
        case 401, 403: throw Failure.badKey
        case 429: throw Failure.rateLimited
        case 500...599: throw Failure.overloaded
        default: throw Failure.unexpected(status)
        }

        let json = try JSONDecoder().decode(JSONValue.self, from: data)
        if json["stop_reason"]?.stringValue == "refusal" { throw Failure.refused }
        guard let content = json["content"], case .array(let blocks) = content else { throw Failure.unexpected(status) }
        let text = blocks
            .filter { $0["type"]?.stringValue == "text" }
            .compactMap { $0["text"]?.stringValue }
            .joined(separator: "\n\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return Reply(text: text, content: content)
    }
}

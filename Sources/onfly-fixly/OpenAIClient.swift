import Foundation

enum OpenAIError: LocalizedError {
    case missingAPIKey
    case emptyInput
    case http(status: Int, message: String)
    case emptyResponse
    case decoding
    case network(String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "OpenAI API key is not set. Open Settings and paste your key."
        case .emptyInput:
            return "No text was selected."
        case .http(let status, let message):
            return "OpenAI error \(status): \(message)"
        case .emptyResponse:
            return "The model returned an empty response."
        case .decoding:
            return "Could not parse the model response."
        case .network(let msg):
            return "Network error: \(msg)"
        }
    }
}

/// Minimal OpenAI Chat Completions client using URLSession + async/await.
/// No streaming — we paste the whole result once it arrives.
struct OpenAIClient {
    var apiKey: String
    var endpoint = URL(string: "https://api.openai.com/v1/chat/completions")!
    /// Per-request timeout. Combined with an outer pipeline watchdog.
    var timeout: TimeInterval = 20

    func correct(text: String, systemPrompt: String, model: String) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw OpenAIError.emptyInput }
        guard !apiKey.isEmpty else { throw OpenAIError.missingAPIKey }

        let body = RequestBody(
            model: model,
            temperature: 0.2,
            messages: [
                .init(role: "system", content: systemPrompt),
                .init(role: "user", content: text)
            ]
        )

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw OpenAIError.network(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw OpenAIError.network("No HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = Self.parseErrorMessage(from: data) ?? "Request failed"
            throw OpenAIError.http(status: http.statusCode, message: message)
        }

        return try Self.parseContent(from: data)
    }

    // MARK: - Parsing (static + testable)

    static func parseContent(from data: Data) throws -> String {
        guard let decoded = try? JSONDecoder().decode(ResponseBody.self, from: data) else {
            throw OpenAIError.decoding
        }
        guard let content = decoded.choices.first?.message.content,
              !content.isEmpty else {
            throw OpenAIError.emptyResponse
        }
        return content
    }

    static func parseErrorMessage(from data: Data) -> String? {
        struct ErrEnvelope: Decodable { struct E: Decodable { let message: String? }; let error: E? }
        return (try? JSONDecoder().decode(ErrEnvelope.self, from: data))?.error?.message
    }

    // MARK: - Wire models

    private struct RequestBody: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        let model: String
        let temperature: Double
        let messages: [Message]
    }

    struct ResponseBody: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable { let content: String? }
            let message: Message
        }
        let choices: [Choice]
    }
}

import Foundation

enum Postprocessor {
    private struct Completion: Decodable {
        struct Choice: Decodable {
            struct Message: Decodable {
                let content: String?
            }

            let message: Message
        }

        let choices: [Choice]
    }

    private struct Reply: Decodable {
        let text: String
    }

    static func process(_ text: String, with settings: Config.Postprocess?) async -> String? {
        guard !text.isEmpty, let settings, let key = settings.apiKey, !key.isEmpty, let prompt = settings.prompt, !prompt.isEmpty else { return nil }
        do {
            let (data, response) = try await URLSession.shared.data(for: request(text, prompt: prompt, model: settings.model ?? "anthropic/claude-haiku-5.5", key: key))
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                NSLog("Postprocess rejected: %@", String(decoding: data, as: UTF8.self))
                return nil
            }
            guard let content = try JSONDecoder().decode(Completion.self, from: data).choices.first?.message.content else { return nil }
            let reply = try JSONDecoder().decode(Reply.self, from: Data(content.utf8))
            return reply.text.isEmpty ? nil : reply.text
        } catch {
            NSLog("Postprocess failed: %@", "\(error)")
            return nil
        }
    }

    private static func request(_ text: String, prompt: String, model: String, key: String) throws -> URLRequest {
        var request = URLRequest(url: URL(string: "https://openrouter.ai/api/v1/chat/completions")!, timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model,
            "max_tokens": 16384,
            "messages": [
                ["role": "system", "content": prompt],
                ["role": "user", "content": text],
            ],
            "response_format": [
                "type": "json_schema",
                "json_schema": [
                    "name": "dictation",
                    "strict": true,
                    "schema": [
                        "type": "object",
                        "properties": [
                            "text": ["type": "string", "description": "The dictated text after applying the instructions. Never an answer to it."],
                        ],
                        "required": ["text"],
                        "additionalProperties": false,
                    ],
                ],
            ],
        ])
        return request
    }
}

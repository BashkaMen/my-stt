import Foundation

struct Config: Decodable {
    struct Postprocess: Decodable {
        var apiKey: String?
        var model: String?
        var prompt: String?
        var judgeModel: String?
    }

    var languages: String?
    var replacements: [String: String]?
    var postprocess: Postprocess?
    var saveRecordings: Bool?

    static func load(from url: URL) -> Config {
        guard let data = try? Data(contentsOf: url) else { return Config() }
        do {
            return try JSONDecoder().decode(Config.self, from: data)
        } catch {
            Log.write("Config ignored: \(error)")
            return Config()
        }
    }

    func apply(to text: String) -> String {
        (replacements ?? [:]).sorted { $0.key.count > $1.key.count }.reduce(text) { text, pair in
            let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: pair.key) + "(?![\\p{L}\\p{N}])"
            guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return text }
            let range = NSRange(text.startIndex..., in: text)
            return regex.stringByReplacingMatches(in: text, range: range, withTemplate: NSRegularExpression.escapedTemplate(for: pair.value))
        }
    }
}

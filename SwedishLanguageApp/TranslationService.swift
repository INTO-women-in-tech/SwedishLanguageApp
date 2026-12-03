import Foundation
import FoundationModels
import Network

/// Translates text using Google Translate when online, falling back to on-device
/// Apple Intelligence (FoundationModels) when offline or when Google fails.
enum AppTranslationService {
    private static let monitor = NWPathMonitor()
    private static let monitorQueue = DispatchQueue(label: "app.translation.network")
    private static var isOnline = true

    static func startMonitoring() {
        monitor.pathUpdateHandler = { path in
            isOnline = path.status == .satisfied
        }
        monitor.start(queue: monitorQueue)
    }

    static func translate(_ text: String, from source: String, to target: String) async throws -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }

        if isOnline {
            if let google = try? await translateWithGoogle(trimmed, from: source, to: target),
               !google.isEmpty {
                return google
            }
        }

        return try await translateOnDevice(trimmed, from: source, to: target)
    }

    /// Google Translate unofficial endpoint (gtx). No API key required.
    private static func translateWithGoogle(_ text: String, from source: String, to target: String) async throws -> String {
        var components = URLComponents(string: "https://translate.googleapis.com/translate_a/single")!
        components.queryItems = [
            .init(name: "client", value: "gtx"),
            .init(name: "sl", value: source),
            .init(name: "tl", value: target),
            .init(name: "dt", value: "t"),
            .init(name: "q", value: text)
        ]
        guard let url = components.url else { throw URLError(.badURL) }

        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        // Response shape: [[["translated","original",null,null,10],...],null,"sv",...]
        guard let json = try JSONSerialization.jsonObject(with: data) as? [Any],
              let segments = json.first as? [Any] else {
            throw URLError(.cannotParseResponse)
        }

        let translated = segments.compactMap { segment -> String? in
            guard let parts = segment as? [Any], let text = parts.first as? String else { return nil }
            return text
        }.joined()

        let result = translated.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !result.isEmpty else { throw URLError(.cannotParseResponse) }
        return result
    }

    @MainActor
    private static func translateOnDevice(_ text: String, from source: String, to target: String) async throws -> String {
        guard case .available = SystemLanguageModel.default.availability else {
            throw TranslationError.unavailable
        }
        let sourceName = languageName(for: source)
        let targetName = languageName(for: target)
        let session = LanguageModelSession(
            instructions: "Translate accurately from \(sourceName) to \(targetName). Preserve meaning, tone, and details. Return only the translated text, no explanation or quotation marks."
        )
        let response = try await session.respond(to: "Translate from \(sourceName) to \(targetName): \(text)")
        let result = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        guard !result.isEmpty else { throw TranslationError.emptyResult }
        return result
    }

    private static func languageName(for code: String) -> String {
        switch code.lowercased() {
        case "sv": return "Swedish"
        case "en": return "English"
        default: return code
        }
    }

    enum TranslationError: LocalizedError {
        case unavailable
        case emptyResult
        var errorDescription: String? {
            switch self {
            case .unavailable: return "Translation is unavailable offline on this device."
            case .emptyResult: return "Translation returned an empty result."
            }
        }
    }
}

import Foundation

// MARK: - MODELS

struct DailyPhrase: Codable, Equatable {
    let swedish: String
    let english: String
    let sourceURL: URL?
}

struct DailyFact: Codable, Equatable {
    let title: String
    let detail: String
    let sourceURL: URL?
    let imageURL: URL?
}

// MARK: - SERVICE

/// Fetches a Swedish phrase and a Swedish culture fact for the current day.
/// Results are cached per day in `UserDefaults`, and a bundled fallback is
/// used whenever the device is offline.
enum DailyContentService {
    private static let defaults = UserDefaults.standard

    private static let phraseKey = "dailyContent.phrase.v1"
    private static let phraseDateKey = "dailyContent.phraseDate.v1"
    private static let factKey = "dailyContent.fact.v1"
    private static let factDateKey = "dailyContent.factDate.v1"

    // MARK: Fallbacks

    static let fallbackPhrases: [DailyPhrase] = [
        DailyPhrase(swedish: "Vad mysigt!", english: "How cozy!", sourceURL: nil),
        DailyPhrase(swedish: "Vi tar en fika.", english: "Let’s have a coffee break.", sourceURL: nil),
        DailyPhrase(swedish: "Det löser sig.", english: "It’ll work out.", sourceURL: nil),
        DailyPhrase(swedish: "Ingen fara.", english: "No worries.", sourceURL: nil),
        DailyPhrase(swedish: "Vilken härlig dag.", english: "What a lovely day.", sourceURL: nil),
        DailyPhrase(swedish: "Ha en bra dag!", english: "Have a good day!", sourceURL: nil),
        DailyPhrase(swedish: "Vi ses snart.", english: "See you soon.", sourceURL: nil)
    ]

    static let fallbackFacts: [DailyFact] = [
        DailyFact(
            title: "Fika is a social ritual",
            detail: "A fika is more than coffee. It’s a little pause to share something warm and sweet with other people.",
            sourceURL: nil,
            imageURL: nil
        ),
        DailyFact(
            title: "Midsummer is a big deal",
            detail: "Many Swedes celebrate around the summer solstice with flowers, music, dancing, and plenty of strawberries.",
            sourceURL: nil,
            imageURL: nil
        ),
        DailyFact(
            title: "Allemansrätten means access to nature",
            detail: "The right of public access lets people enjoy much of Sweden’s countryside, with a responsibility to respect nature and landowners.",
            sourceURL: nil,
            imageURL: nil
        ),
        DailyFact(
            title: "Lagom is about balance",
            detail: "Lagom is often used for something that feels just right: not too much and not too little.",
            sourceURL: nil,
            imageURL: nil
        ),
        DailyFact(
            title: "The Dala horse is a national symbol",
            detail: "Carved and painted wooden horses from Dalarna have been made for centuries and are now one of Sweden’s best-known folk symbols.",
            sourceURL: nil,
            imageURL: nil
        ),
        DailyFact(
            title: "Lördagsgodis is a Saturday tradition",
            detail: "Many Swedish families keep Saturday sweets to a single day of the week, a habit that goes back to mid-century health advice.",
            sourceURL: nil,
            imageURL: nil
        )
    ]

    static func fallbackPhrase(for date: Date = .now) -> DailyPhrase {
        fallbackPhrases[(dayOfYear(for: date) - 1) % fallbackPhrases.count]
    }

    static func fallbackFact(for date: Date = .now) -> DailyFact {
        fallbackFacts[(dayOfYear(for: date) - 1) % fallbackFacts.count]
    }

    // MARK: Cache

    static func cachedPhrase(for date: Date = .now) -> (phrase: DailyPhrase, isFresh: Bool) {
        let isFresh = defaults.string(forKey: phraseDateKey) == dayKey(for: date)
        if let data = defaults.data(forKey: phraseKey),
           let phrase = try? JSONDecoder().decode(DailyPhrase.self, from: data) {
            return (phrase, isFresh)
        }
        return (fallbackPhrase(for: date), false)
    }

    static func cachedFact(for date: Date = .now) -> (fact: DailyFact, isFresh: Bool) {
        let isFresh = defaults.string(forKey: factDateKey) == dayKey(for: date)
        if let data = defaults.data(forKey: factKey),
           let fact = try? JSONDecoder().decode(DailyFact.self, from: data) {
            return (fact, isFresh)
        }
        return (fallbackFact(for: date), false)
    }

    /// Records that today's phrase was already fetched (or attempted), so the
    /// app never requests it more than once per calendar day.
    static func markPhraseChecked(for date: Date = .now) {
        defaults.set(dayKey(for: date), forKey: phraseDateKey)
    }

    /// Records that today's culture fact was already fetched (or attempted).
    static func markFactChecked(for date: Date = .now) {
        defaults.set(dayKey(for: date), forKey: factDateKey)
    }

    // MARK: Fetch phrase

    static func fetchPhrase(for date: Date = .now) async -> DailyPhrase? {
        guard var components = URLComponents(string: "https://tatoeba.org/en/api_v0/search") else {
            return nil
        }
        components.queryItems = [
            URLQueryItem(name: "from", value: "swe"),
            URLQueryItem(name: "to", value: "eng"),
            URLQueryItem(name: "sort", value: "random"),
            URLQueryItem(name: "has_audio", value: "yes"),
            URLQueryItem(name: "limit", value: "60")
        ]
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("SwedishLanguageApp/1.0 (daily phrase)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }

            let payload = try JSONDecoder().decode(TatoebaResponse.self, from: data)
            let candidates: [DailyPhrase] = payload.results.compactMap { sentence in
                let swedish = sentence.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !swedish.isEmpty, !containsName(swedish) else { return nil }
                let wordCount = swedish.split(whereSeparator: \.isWhitespace).count
                guard (3...12).contains(wordCount) else { return nil }

                let english = sentence.translations
                    .flatMap { $0 }
                    .first(where: { $0.lang == "eng" })?
                    .text
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard let english, !english.isEmpty else { return nil }

                return DailyPhrase(
                    swedish: swedish,
                    english: english,
                    sourceURL: URL(string: "https://tatoeba.org/en/sentences/show/\(sentence.id)")
                )
            }

            guard !candidates.isEmpty else { return nil }
            let phrase = candidates[dayOfYear(for: date) % candidates.count]
            store(phrase, for: date)
            return phrase
        } catch {
            return nil
        }
    }

    // MARK: Fetch fact

    static func fetchFact(for date: Date = .now) async -> DailyFact? {
        guard let titles = await fetchCultureTitles(), !titles.isEmpty else { return nil }

        let startIndex = dayOfYear(for: date) % titles.count
        for offset in 0..<min(6, titles.count) {
            let title = titles[(startIndex + offset) % titles.count]
            if let fact = await fetchSummary(for: title) {
                store(fact, for: date)
                return fact
            }
        }
        return nil
    }

    private static func fetchCultureTitles() async -> [String]? {
        guard var components = URLComponents(string: "https://en.wikipedia.org/w/api.php") else {
            return nil
        }
        components.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "list", value: "categorymembers"),
            URLQueryItem(name: "cmtitle", value: "Category:Culture_of_Sweden"),
            URLQueryItem(name: "cmlimit", value: "500"),
            URLQueryItem(name: "cmtype", value: "page"),
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "formatversion", value: "2")
        ]
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("SwedishLanguageApp/1.0 (daily culture fact)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let payload = try JSONDecoder().decode(CategoryResponse.self, from: data)
            let titles = (payload.query?.categorymembers ?? [])
                .map(\.title)
                .filter(isUsefulTitle)
                .sorted()
            return titles
        } catch {
            return nil
        }
    }

    private static func fetchSummary(for title: String) async -> DailyFact? {
        guard let encoded = title.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://en.wikipedia.org/api/rest_v1/page/summary/\(encoded)") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("SwedishLanguageApp/1.0 (daily culture fact)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            let summary = try JSONDecoder().decode(SummaryResponse.self, from: data)
            let extract = summary.extract.trimmingCharacters(in: .whitespacesAndNewlines)
            guard extract.count >= 100,
                  !extract.localizedCaseInsensitiveContains("may refer to"),
                  !extract.localizedCaseInsensitiveContains("can refer to") else {
                return nil
            }

            return DailyFact(
                title: summary.title ?? title,
                detail: shortened(extract),
                sourceURL: summary.contentURLs?.desktop?.page,
                imageURL: summary.thumbnail?.source
            )
        } catch {
            return nil
        }
    }

    // MARK: Helpers

    private static func store(_ phrase: DailyPhrase, for date: Date) {
        guard let data = try? JSONEncoder().encode(phrase) else { return }
        defaults.set(data, forKey: phraseKey)
        defaults.set(dayKey(for: date), forKey: phraseDateKey)
    }

    private static func store(_ fact: DailyFact, for date: Date) {
        guard let data = try? JSONEncoder().encode(fact) else { return }
        defaults.set(data, forKey: factKey)
        defaults.set(dayKey(for: date), forKey: factDateKey)
    }

    private static func dayKey(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .dayOfYear], from: date)
        return "\(components.year ?? 0)-\(components.dayOfYear ?? 0)"
    }

    private static func dayOfYear(for date: Date) -> Int {
        Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
    }

    private static let ignoredNames: Set<String> = [
        "Tom", "Mary", "John", "Jane", "Peter", "Farshad", "Sami", "Hans", "Anna"
    ]

    private static func containsName(_ text: String) -> Bool {
        let words = text.split(whereSeparator: { !$0.isLetter }).map(String.init)
        return words.contains { ignoredNames.contains($0) }
    }

    private static func isUsefulTitle(_ title: String) -> Bool {
        let lowercased = title.lowercased()
        let ignoredFragments = [
            "list of", "index of", "outline of", "timeline of",
            "(disambiguation)", "category:", "wikipedia:"
        ]
        return !ignoredFragments.contains { lowercased.contains($0) }
    }

    private static func shortened(_ text: String, limit: Int = 430) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed }
        let prefix = trimmed.prefix(limit)
        if let sentenceEnd = prefix.lastIndex(where: { ".!?".contains($0) }) {
            return String(prefix[...sentenceEnd])
        }
        return String(prefix) + "…"
    }
}

// MARK: - RESPONSE TYPES

private struct TatoebaResponse: Decodable {
    let results: [TatoebaSentence]
}

private struct TatoebaSentence: Decodable {
    let id: Int
    let text: String
    let translations: [[TatoebaTranslation]]
}

private struct TatoebaTranslation: Decodable {
    let text: String
    let lang: String
}

private struct CategoryResponse: Decodable {
    struct Query: Decodable {
        let categorymembers: [Member]
    }

    struct Member: Decodable {
        let title: String
    }

    let query: Query?
}

private struct SummaryResponse: Decodable {
    struct ContentURLs: Decodable {
        struct Project: Decodable {
            let page: URL?
        }

        let desktop: Project?
    }

    struct Thumbnail: Decodable {
        let source: URL?
    }

    let title: String?
    let extract: String
    let contentURLs: ContentURLs?
    let thumbnail: Thumbnail?

    private enum CodingKeys: String, CodingKey {
        case title
        case extract
        case contentURLs = "content_urls"
        case thumbnail
    }
}

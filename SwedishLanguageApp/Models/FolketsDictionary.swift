import Foundation

nonisolated struct FolketsDictionaryEntry: Identifiable, Sendable {
    struct Example: Sendable {
        let swedish: String
        let english: String?
    }

    struct Synonym: Sendable {
        let word: String
        let rating: String?
    }

    let headword: String
    let partOfSpeech: String
    let translations: [String]
    let swedishDefinitions: [String]
    let pronunciation: String
    let inflections: [String]
    let examples: [Example]
    let idioms: [Example]
    let synonyms: [Synonym]
    let audioURL: URL?
    fileprivate let searchIndex: String

    var id: String { headword }
    var englishSummary: String { translations.joined(separator: ", ") }

    var alphabetIndex: String? {
        for scalar in headword.unicodeScalars where CharacterSet.letters.contains(scalar) {
            return String(scalar).uppercased(with: Locale(identifier: "sv_SE"))
        }
        return nil
    }

    fileprivate init(headword: String, record: JSONEntry) {
        self.headword = headword
        partOfSpeech = Self.categoryName(record.category ?? "")
        translations = record.translations ?? []
        swedishDefinitions = record.definitions ?? []
        pronunciation = record.pronunciation ?? ""
        inflections = record.inflections ?? []
        examples = record.examples?.compactMap { $0.example } ?? []
        idioms = record.idioms?.compactMap { $0.example } ?? []
        synonyms = record.synonyms?.compactMap { $0.synonym } ?? []
        audioURL = record.audio.flatMap(URL.init(string:))
        let searchableValues = [headword, partOfSpeech, pronunciation]
            + translations + swedishDefinitions + inflections
            + examples.flatMap { [$0.swedish, $0.english ?? ""] }
            + idioms.flatMap { [$0.swedish, $0.english ?? ""] }
            + synonyms.map(\.word)
        searchIndex = searchableValues.joined(separator: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
    }

    private static func categoryName(_ code: String) -> String {
        switch code {
        case "nn": "Noun"
        case "vb": "Verb"
        case "jj": "Adjective"
        case "ab": "Adverb"
        case "pn": "Pronoun"
        case "pp": "Preposition"
        case "pm": "Proper noun"
        case "rg": "Numeral"
        case "kn": "Conjunction"
        case "in": "Interjection"
        case "hp": "Interrogative pronoun"
        case "ps": "Possessive pronoun"
        case "sn": "Subjunction"
        case "abbrev": "Abbreviation"
        case "prefix": "Prefix"
        case "suffix": "Suffix"
        case "": ""
        default: code
        }
    }
}

private nonisolated struct JSONEntry: Decodable {
    let translations: [String]?
    let category: String?
    let definitions: [String]?
    let pronunciation: String?
    let inflections: [String]?
    let examples: [JSONPhrase]?
    let idioms: [JSONPhrase]?
    let synonyms: [JSONSynonym]?
    let audio: String?

    enum CodingKeys: String, CodingKey {
        case translations = "t"
        case category = "c"
        case definitions = "d"
        case pronunciation = "p"
        case inflections = "i"
        case examples = "e"
        case idioms = "id"
        case synonyms = "s"
        case audio = "a"
    }
}

private nonisolated struct JSONPhrase: Decodable {
    let swedish: String?
    let english: String?

    enum CodingKeys: String, CodingKey {
        case swedish = "v"
        case english = "t"
    }

    var example: FolketsDictionaryEntry.Example? {
        guard let swedish, !swedish.isEmpty else { return nil }
        return .init(swedish: swedish, english: english)
    }
}

private nonisolated struct JSONSynonym: Decodable {
    let word: String?
    let rating: String?

    enum CodingKeys: String, CodingKey {
        case word = "v"
        case rating = "l"
    }

    var synonym: FolketsDictionaryEntry.Synonym? {
        guard let word, !word.isEmpty else { return nil }
        return .init(word: word, rating: rating)
    }
}

enum FolketsDictionaryError: LocalizedError {
    case fileMissing
    case invalidJSON

    var errorDescription: String? {
        switch self {
        case .fileMissing:
            "The bundled Folkets dictionary file could not be found."
        case .invalidJSON:
            "The bundled Folkets dictionary file could not be read."
        }
    }
}

actor FolketsDictionaryStore {
    static let shared = FolketsDictionaryStore()

    private var entries: [FolketsDictionaryEntry]?

    func search(_ query: String, limit: Int = 60) throws -> [FolketsDictionaryEntry] {
        if entries == nil {
            entries = try Self.loadEntries()
        }

        guard let entries else { throw FolketsDictionaryError.invalidJSON }
        let searchText = query.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
        guard !searchText.isEmpty else { return Array(entries.prefix(limit)) }

        return entries
            .filter { $0.searchIndex.contains(searchText) }
            .sorted { first, second in
                let firstRank = Self.rank(first.headword, query: searchText)
                let secondRank = Self.rank(second.headword, query: searchText)
                if firstRank != secondRank { return firstRank < secondRank }
                return first.headword.localizedStandardCompare(second.headword) == .orderedAscending
            }
            .prefix(limit)
            .map { $0 }
    }

    func entries(forLetter letter: String) throws -> [FolketsDictionaryEntry] {
        if entries == nil {
            entries = try Self.loadEntries()
        }

        guard let entries else { throw FolketsDictionaryError.invalidJSON }
        return entries.filter { $0.alphabetIndex == letter }
    }

    func entry(forHeadword headword: String) throws -> FolketsDictionaryEntry? {
        if entries == nil {
            entries = try Self.loadEntries()
        }

        guard let entries else { throw FolketsDictionaryError.invalidJSON }
        let normalized = Self.normalizedHeadword(headword)
        return entries.first { Self.normalizedHeadword($0.headword) == normalized }
    }

    func entry(forEnglishTranslation translation: String) throws -> FolketsDictionaryEntry? {
        if entries == nil {
            entries = try Self.loadEntries()
        }

        guard let entries else { throw FolketsDictionaryError.invalidJSON }
        let normalized = Self.normalizedHeadword(translation)
        return entries.first { entry in
            entry.translations.contains { Self.normalizedHeadword($0) == normalized }
        }
    }

    private static func normalizedHeadword(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
    }

    private static func loadEntries() throws -> [FolketsDictionaryEntry] {
        guard let url = Bundle.main.url(forResource: "folkets_sv_en_public", withExtension: "json") else {
            throw FolketsDictionaryError.fileMissing
        }
        let data = try Data(contentsOf: url)
        let records: [String: JSONEntry]
        do {
            records = try JSONDecoder().decode([String: JSONEntry].self, from: data)
        } catch {
            throw FolketsDictionaryError.invalidJSON
        }
        return records.map { FolketsDictionaryEntry(headword: $0.key, record: $0.value) }
            .sorted { $0.headword.localizedStandardCompare($1.headword) == .orderedAscending }
    }

    private static func rank(_ headword: String, query: String) -> Int {
        let normalized = headword.folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "sv_SE")
        )
        if normalized == query { return 0 }
        if normalized.hasPrefix(query) { return 1 }
        if normalized.contains(query) { return 2 }
        return 3
    }
}

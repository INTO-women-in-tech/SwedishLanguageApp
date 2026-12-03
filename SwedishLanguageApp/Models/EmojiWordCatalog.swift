import Foundation

/// One emoji paired with its Swedish word and English gloss.
struct EmojiWordEntry: Hashable, Sendable {
    let emoji: String
    let swedish: String
    let english: String
    /// Extra exact answers accepted for this emoji, such as "mom" for Mamma.
    let exactAliases: [String]
    /// Descriptive keywords from CLDR, used as a fallback when matching saved words.
    let keywords: [String]
    let isCurated: Bool
}

/// Offline emoji to Swedish word catalogue.
///
/// The bundled `EmojiWords.json` is generated from Unicode CLDR Swedish and
/// English annotations and covers every fully-qualified emoji in Unicode 18.
/// CLDR data is © Unicode, Inc., licensed under Unicode-3.0.
/// A hand-written curated list sits on top so words that are common in this app
/// (Kaffe, Köttbullar, Fika, and so on) keep their familiar translations.
enum EmojiWordCatalog {
    static let shared = Catalog()

    /// Lowercase, diacritic-insensitive form used for matching.
    static func normalized(_ value: String) -> String {
        var text = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "sv_SE"))

        for prefix in ["att ", "en ", "ett ", "to ", "the ", "a ", "an "] where text.hasPrefix(prefix) {
            text.removeFirst(prefix.count)
            break
        }

        let allowed = CharacterSet.alphanumerics.union(.whitespaces)
        text = String(text.unicodeScalars.filter { allowed.contains($0) })
        return text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// CLDR stores emoji without U+FE0F, so compare using the same form.
    static func normalizedEmoji(_ value: String) -> String {
        value.replacingOccurrences(of: "\u{FE0F}", with: "")
    }

    /// Present a Swedish word with a leading capital in the quiz.
    static func displayForm(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return trimmed }
        return String(first).uppercased() + trimmed.dropFirst()
    }

    static func firstEmoji(in text: String) -> String? {
        for character in text {
            let hasEmojiScalar = character.unicodeScalars.contains { scalar in
                (scalar.properties.isEmoji && scalar.value > 0x7F) || scalar.value == 0x20E3
            }
            if hasEmojiScalar { return String(character) }
        }
        return nil
    }

    final class Catalog {
        let curated: [EmojiWordEntry]
        let quizEntries: [EmojiWordEntry]
        let optionPool: [String]

        private let byEmoji: [String: EmojiWordEntry]
        private let exactIndex: [String: EmojiWordEntry]
        private let keywordIndex: [String: [EmojiWordEntry]]

        init() {
            let curated = Self.curatedEntries
            self.curated = curated

            var exactIndex: [String: EmojiWordEntry] = [:]
            var keywordIndex: [String: [EmojiWordEntry]] = [:]
            var byEmoji: [String: EmojiWordEntry] = [:]
            var allEntries: [EmojiWordEntry] = []

            func register(_ entry: EmojiWordEntry) {
                for alias in [entry.swedish, entry.english] + entry.exactAliases {
                    let key = EmojiWordCatalog.normalized(alias)
                    guard !key.isEmpty, exactIndex[key] == nil else { continue }
                    exactIndex[key] = entry
                }
                for keyword in entry.keywords {
                    let key = EmojiWordCatalog.normalized(keyword)
                    guard !key.isEmpty else { continue }
                    keywordIndex[key, default: []].append(entry)
                }
            }

            // Curated entries win over the generated catalogue.
            for entry in curated {
                register(entry)
                byEmoji[EmojiWordCatalog.normalizedEmoji(entry.emoji)] = entry
                allEntries.append(entry)
            }

            for decoded in Self.loadGeneratedEntries() {
                let emojiKey = EmojiWordCatalog.normalizedEmoji(decoded.emoji)
                guard byEmoji[emojiKey] == nil else { continue }

                let entry = EmojiWordEntry(
                    emoji: decoded.emoji,
                    swedish: EmojiWordCatalog.displayForm(decoded.swedish),
                    english: decoded.english,
                    exactAliases: [],
                    keywords: decoded.swedishKeywords + decoded.englishKeywords,
                    isCurated: false
                )
                register(entry)
                byEmoji[emojiKey] = entry
                allEntries.append(entry)
            }

            self.byEmoji = byEmoji
            self.exactIndex = exactIndex
            self.keywordIndex = keywordIndex

            let eligible = allEntries.filter(Self.isQuizEligible)
            self.quizEntries = eligible

            var seenAnswers = Set<String>()
            var options: [String] = []
            for entry in eligible {
                let key = EmojiWordCatalog.normalized(entry.swedish)
                guard !key.isEmpty, seenAnswers.insert(key).inserted else { continue }
                options.append(entry.swedish)
            }
            self.optionPool = options
        }

        /// Find the emoji that best matches a saved Swedish word and its English translation.
        func entry(forSwedish swedish: String, english: String) -> EmojiWordEntry? {
            if let emoji = EmojiWordCatalog.firstEmoji(in: swedish) {
                let key = EmojiWordCatalog.normalizedEmoji(emoji)
                if let entry = byEmoji[key] { return entry }
            }

            let keys = [swedish, english]
                .map(EmojiWordCatalog.normalized)
                .filter { !$0.isEmpty }

            for key in keys {
                if let entry = exactIndex[key] { return entry }
            }

            // Keyword matching is only trusted when it is specific.
            for key in keys {
                guard let matches = keywordIndex[key], !matches.isEmpty else { continue }
                let unique = Dictionary(grouping: matches, by: { $0.swedish })
                if unique.count == 1, let entry = matches.first { return entry }
                if let shortest = matches.min(by: { $0.swedish.count < $1.swedish.count }) {
                    return shortest
                }
            }

            return nil
        }

        func curatedEntry(for emoji: String) -> EmojiWordEntry? {
            byEmoji[EmojiWordCatalog.normalizedEmoji(emoji)]
        }

        private static func isQuizEligible(_ entry: EmojiWordEntry) -> Bool {
            let scalars = entry.emoji.unicodeScalars
            if scalars.contains(where: {
                (0x1F3FB...0x1F3FF).contains($0.value) || $0.value == 0x200D
            }) {
                return false
            }
            // Single regional indicators are not flags on their own.
            if scalars.contains(where: { (0x1F1E6...0x1F1FF).contains($0.value) }) {
                return false
            }

            let name = entry.swedish.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, !name.contains(":") else { return false }
            let lowered = name.lowercased()
            guard !lowered.contains("keycap"), !lowered.contains("tangent:") else { return false }

            let tokens = Set(lowered.split(whereSeparator: \.isWhitespace).map(String.init))
            let abstractTokens: Set<String> = [
                "pil", "pilar", "knapp", "knappen", "symbol", "tecken", "markering",
                "tangent", "ruta", "cirkel", "kvadrat", "upphovsrättssymbol"
            ]
            guard tokens.isDisjoint(with: abstractTokens) else { return false }

            let blockedFragments = ["knapp", "tangent", "symbol", "tecken", "markering", "upphovsrätt", "varumärke"]
            guard !blockedFragments.contains(where: { lowered.contains($0) }) else { return false }
            if lowered.contains("pil"), !lowered.contains("båge") { return false }

            let wordCount = name.split(whereSeparator: \.isWhitespace).count
            return wordCount <= 3 && name.count <= 28
        }

        private static func loadGeneratedEntries() -> [GeneratedEntry] {
            guard
                let url = Bundle.main.url(forResource: "EmojiWords", withExtension: "json"),
                let data = try? Data(contentsOf: url),
                let file = try? JSONDecoder().decode(CatalogFile.self, from: data)
            else {
                return []
            }
            return file.entries
        }

        // MARK: Curated words

        private static let curatedEntries: [EmojiWordEntry] = {
            let raw: [(String, String, String, [String])] = [
                // Greetings and everyday
                ("👋", "Hej", "Hello", []),
                ("🙋", "Hejdå", "Goodbye", []),
                ("🙏", "Tack", "Thank you", []),
                ("😔", "Förlåt", "Sorry", []),
                ("✅", "Ja", "Yes", []),
                ("❌", "Nej", "No", []),
                ("🌅", "God morgon", "Good morning", []),
                ("🌙", "God natt", "Good night", []),

                // Numbers
                ("1️⃣", "Ett", "One", []),
                ("2️⃣", "Två", "Two", []),
                ("3️⃣", "Tre", "Three", []),
                ("4️⃣", "Fyra", "Four", []),
                ("5️⃣", "Fem", "Five", []),
                ("🔟", "Tio", "Ten", []),

                // Food and drink
                ("☕️", "Kaffe", "Coffee", []),
                ("🫖", "Te", "Tea", []),
                ("💧", "Vatten", "Water", []),
                ("🍞", "Bröd", "Bread", []),
                ("🧈", "Smör", "Butter", []),
                ("🧀", "Ost", "Cheese", []),
                ("🍖", "Köttbullar", "Meatballs", ["meatball"]),
                ("🐟", "Lax", "Salmon", []),
                ("📋", "Meny", "Menu", []),
                ("🧾", "Notan", "The bill", ["bill", "check"]),
                ("🍽️", "Äta", "To eat", ["eat"]),
                ("🧁", "Fika", "Coffee break", []),
                ("🍎", "Äpple", "Apple", []),
                ("🥛", "Mjölk", "Milk", []),
                ("🍦", "Glass", "Ice cream", []),
                ("🍕", "Pizza", "Pizza", []),
                ("🥔", "Potatis", "Potato", []),
                ("🥕", "Morot", "Carrot", []),
                ("🍓", "Jordgubbe", "Strawberry", []),
                ("🥚", "Ägg", "Egg", []),

                // Travel
                ("✈️", "Flygplats", "Airport", []),
                ("🚆", "Tåg", "Train", []),
                ("🚌", "Buss", "Bus", []),
                ("🏨", "Hotell", "Hotel", []),
                ("🗺️", "Karta", "Map", []),
                ("⬅️", "Vänster", "Left", []),
                ("➡️", "Höger", "Right", []),
                ("🎫", "Biljett", "Ticket", []),
                ("🆘", "Hjälp", "Help", []),
                ("🧳", "Resa", "To travel", ["travel", "trip"]),
                ("🚗", "Bil", "Car", []),

                // Family and people
                ("👩", "Mamma", "Mum", ["mom", "mother"]),
                ("👨", "Pappa", "Dad", ["father"]),
                ("👧", "Syster", "Sister", []),
                ("👦", "Bror", "Brother", []),
                ("👵", "Farmor", "Grandma", ["grandmother"]),
                ("👴", "Farfar", "Grandpa", ["grandfather"]),
                ("👶", "Barn", "Child", ["baby", "kid"]),
                ("🫂", "Vän", "Friend", []),
                ("🤵", "Man", "Husband", ["man"]),
                ("👰", "Fru", "Wife", []),

                // Free time
                ("🏖️", "Fritid", "Free time", ["leisure"]),
                ("🧩", "Hobby", "Hobby", []),
                ("😴", "Vila", "To rest", ["rest"]),
                ("🚶", "Promenera", "To go for a walk", ["walk"]),
                ("📖", "Läsa", "To read", ["read"]),
                ("👀", "Titta", "To watch", ["watch", "look"]),
                ("🎬", "Film", "Film / Movie", ["movie"]),
                ("🎮", "Spel", "Game", []),
                ("🕹️", "Spela", "To play", ["play"]),
                ("🍳", "Laga mat", "To cook", ["cook"]),
                ("🌻", "Trädgård", "Garden", []),
                ("🖌️", "Måla", "To paint", ["paint"]),
                ("🪡", "Sy", "To sew", ["sew"]),
                ("🧶", "Sticka", "To knit", ["knit"]),
                ("📷", "Fotografera", "To photograph", ["photograph", "photo"]),
                ("🧵", "Virka", "To crochet", ["crochet"]),
                ("💃", "Dansa", "To dance", ["dance"]),

                // Sports
                ("⚽️", "Fotboll", "Football", ["soccer"]),
                ("🏊", "Simma", "To swim", ["swim"]),
                ("🏃", "Springa", "To run", ["run"]),
                ("🚴", "Cykla", "To cycle", ["cycle", "bike"]),
                ("⛷️", "Skidor", "Skis", ["ski"]),
                ("🎾", "Tennis", "Tennis", []),
                ("🏋️", "Gym", "Gym", []),
                ("💪", "Träna", "To train", ["train", "exercise"]),

                // Music and arts
                ("🎵", "Musik", "Music", []),
                ("🎤", "Sjunga", "To sing", ["sing"]),
                ("🎸", "Gitarr", "Guitar", []),
                ("🎹", "Piano", "Piano", []),
                ("🎨", "Konst", "Art", []),
                ("🎭", "Teater", "Theatre", ["theater"]),
                ("🎶", "Konsert", "Concert", []),
                ("🎼", "Melodi", "The melody", ["melody"]),

                // Everyday extras
                ("🐕", "Hund", "Dog", []),
                ("🐈", "Katt", "Cat", []),
                ("🐴", "Häst", "Horse", []),
                ("☀️", "Sol", "Sun", []),
                ("🌧️", "Regn", "Rain", []),
                ("❄️", "Snö", "Snow", []),
                ("🌳", "Träd", "Tree", []),
                ("🌸", "Blomma", "Flower", []),
                ("📚", "Bok", "Book", []),
                ("🏠", "Hus", "House", []),
                ("⏰", "Klocka", "Clock", []),
                ("📱", "Telefon", "Phone", []),
                ("💻", "Dator", "Computer", []),
                ("🐦", "Fågel", "Bird", [])
            ]

            return raw.map { emoji, swedish, english, aliases in
                EmojiWordEntry(
                    emoji: emoji,
                    swedish: swedish,
                    english: english,
                    exactAliases: aliases,
                    keywords: [],
                    isCurated: true
                )
            }
        }()
    }
}

// MARK: - Generated catalogue file

private struct CatalogFile: Decodable {
    let version: Int
    let entries: [GeneratedEntry]
}

private struct GeneratedEntry: Decodable {
    let emoji: String
    let swedish: String
    let english: String
    let swedishKeywords: [String]
    let englishKeywords: [String]

    private enum CodingKeys: String, CodingKey {
        case emoji = "e"
        case swedish = "s"
        case english = "n"
        case swedishKeywords = "sk"
        case englishKeywords = "ek"
    }
}

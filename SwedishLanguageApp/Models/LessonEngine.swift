import Foundation
import SwiftData

enum LessonTaskType: String, CaseIterable, Sendable {
    case selection
    case listening
    case translation
    case sentenceBuilding
    case speaking
    case spelling

    var title: String {
        switch self {
        case .selection: "Choose the meaning"
        case .listening: "Listen and choose"
        case .translation: "Translate to Swedish"
        case .sentenceBuilding: "Build the sentence"
        case .speaking: "Say the Swedish word"
        case .spelling: "Spell the Swedish word"
        }
    }

    var symbol: String {
        switch self {
        case .selection: "list.bullet"
        case .listening: "ear"
        case .translation: "character.bubble"
        case .sentenceBuilding: "rectangle.split.3x1"
        case .speaking: "mic.fill"
        case .spelling: "keyboard.fill"
        }
    }
}

nonisolated struct LessonLevel: Identifiable, Sendable, Equatable {
    let number: Int

    var id: Int { number }
    var title: String { "Level \(number)" }
}

nonisolated struct LessonQuestion: Identifiable, Sendable {
    let id: UUID
    let type: LessonTaskType
    let targetWordID: UUID
    let swedish: String
    let english: String
    let options: [String]
    let sentenceTokens: [String]
    let sentenceAnswer: [String]

    init(
        id: UUID = UUID(),
        type: LessonTaskType,
        targetWordID: UUID,
        swedish: String,
        english: String,
        options: [String] = [],
        sentenceTokens: [String] = [],
        sentenceAnswer: [String] = []
    ) {
        self.id = id
        self.type = type
        self.targetWordID = targetWordID
        self.swedish = swedish
        self.english = english
        self.options = options
        self.sentenceTokens = sentenceTokens
        self.sentenceAnswer = sentenceAnswer
    }
}

nonisolated struct LessonUnit: Identifiable, Sendable {
    let id: UUID
    let title: String
    let themeID: String
    let level: LessonLevel
    let questions: [LessonQuestion]

    init(
        id: UUID = UUID(),
        title: String,
        themeID: String,
        level: LessonLevel,
        questions: [LessonQuestion]
    ) {
        self.id = id
        self.title = title
        self.themeID = themeID
        self.level = level
        self.questions = questions
    }
}

private struct LessonWordSnapshot: Sendable {
    let id: UUID
    let swedish: String
    let english: String
    let themeID: String
    let difficulty: Double
}

private nonisolated struct LessonSentence {
    let swedish: String
    let english: String

    var tokens: [String] {
        swedish.split(whereSeparator: \.isWhitespace).map(String.init)
    }
}

enum LessonGenerationError: LocalizedError {
    case noWords

    var errorDescription: String? {
        "This topic needs more saved words. Add its starter vocabulary and try again."
    }
}

@ModelActor
actor LessonGenerator {
    func generateLesson(themeID: String, title: String, level: LessonLevel) throws -> LessonUnit {
        let storedWords = try modelContext.fetch(FetchDescriptor<SwedishWord>())
        let snapshots = storedWords.compactMap { word -> LessonWordSnapshot? in
            let english = word.translation.trimmingCharacters(in: .whitespacesAndNewlines)
            let swedish = word.text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !swedish.isEmpty, !english.isEmpty else { return nil }
            return LessonWordSnapshot(
                id: word.id,
                swedish: swedish,
                english: english,
                themeID: word.lessonID,
                difficulty: word.difficultyScore
            )
        }

        let themeWords = snapshots.filter { $0.themeID == themeID }
        guard themeWords.count >= 4 else { throw LessonGenerationError.noWords }

        let ordered = themeWords.sorted {
            if $0.difficulty != $1.difficulty { return $0.difficulty < $1.difficulty }
            return $0.swedish.localizedStandardCompare($1.swedish) == .orderedAscending
        }
        let levelNumber = min(max(level.number, 1), 5)
        let levelOffset = min((levelNumber - 1) * 4, max(0, ordered.count - 1))
        let levelSize = min(ordered.count, 6 + (levelNumber * 2))
        let focusedWords = Array(ordered.dropFirst(levelOffset).prefix(levelSize))
        let reviewWords = levelNumber > 1 ? Array(ordered.prefix(min(2, ordered.count))) : []
        var seenIDs = Set<UUID>()
        let chosen = (focusedWords + reviewWords).filter { seenIDs.insert($0.id).inserted }
        guard !chosen.isEmpty else { throw LessonGenerationError.noWords }

        let questionTypes: [LessonTaskType]
        switch levelNumber {
        case 1:
            questionTypes = [.selection, .listening, .selection, .listening, .speaking]
        case 2:
            questionTypes = [.selection, .listening, .translation, .selection, .listening, .speaking]
        case 3:
            questionTypes = [.selection, .listening, .translation, .sentenceBuilding, .speaking, .spelling]
        default:
            questionTypes = [.listening, .translation, .sentenceBuilding, .selection, .speaking, .spelling]
        }
        let distractorPool = levelNumber < 3 ? themeWords : snapshots
        let questions = chosen.enumerated().map { index, word in
            let type = questionTypes[index % questionTypes.count]
            let distractors = makeDistractors(for: word, from: distractorPool)
            if type == .sentenceBuilding {
                let sentence = sentence(for: word)
                let answer = sentence.tokens
                return LessonQuestion(
                    type: type,
                    targetWordID: word.id,
                    swedish: word.swedish,
                    english: sentence.english,
                    sentenceTokens: answer.shuffled(),
                    sentenceAnswer: answer
                )
            }
            let options = ([word.swedish] + distractors.map(\.swedish)).shuffled()
            return LessonQuestion(
                type: type,
                targetWordID: word.id,
                swedish: word.swedish,
                english: word.english,
                options: options
            )
        }

        // Ensure at least one speaking and one spelling question per level
        var finalQuestions = questions
        if !finalQuestions.contains(where: { $0.type == .speaking }) {
            finalQuestions.append(LessonQuestion(
                type: .speaking,
                targetWordID: chosen[0].id,
                swedish: chosen[0].swedish,
                english: chosen[0].english
            ))
        }
        if !finalQuestions.contains(where: { $0.type == .spelling }) {
            let spellingWord = chosen.count > 1 ? chosen[1] : chosen[0]
            finalQuestions.append(LessonQuestion(
                type: .spelling,
                targetWordID: spellingWord.id,
                swedish: spellingWord.swedish,
                english: spellingWord.english
            ))
        }

        return LessonUnit(
            title: title,
            themeID: themeID,
            level: level,
            questions: finalQuestions
        )
    }

    private func makeDistractors(
        for target: LessonWordSnapshot,
        from words: [LessonWordSnapshot]
    ) -> [LessonWordSnapshot] {
        var seenWords: Set<String> = [target.swedish]
        let candidates = words.filter { word in
            guard word.id != target.id else { return false }
            return seenWords.insert(word.swedish).inserted
        }
        let targetLength = target.swedish.count
        return candidates.sorted { first, second in
            let firstScore = abs(first.swedish.count - targetLength) * 2
                + abs(first.english.count - target.english.count)
            let secondScore = abs(second.swedish.count - targetLength) * 2
                + abs(second.english.count - target.english.count)
            if firstScore != secondScore { return firstScore < secondScore }
            return first.swedish.localizedStandardCompare(second.swedish) == .orderedAscending
        }.prefix(3).map { $0 }
    }

    private func sentence(for word: LessonWordSnapshot) -> LessonSentence {
        let swedish = word.swedish.lowercased(with: Locale(identifier: "sv_SE"))
        let english = word.english
            .replacingOccurrences(of: "To ", with: "", options: .caseInsensitive)
            .lowercased()
        let key = swedish.folding(
            options: [.caseInsensitive, .diacriticInsensitive],
            locale: Locale(identifier: "sv_SE")
        )

        // Theme-specific sentence templates with the target word embedded
        let templates: [String: (String, String)] = [
            "greetings": ("Jag säger %@.", "I say %@."),
            "numbers": ("Jag räknar till %@.", "I count to %@."),
            "food": ("Jag vill ha %@.", "I want %@."),
            "travel": ("Jag behöver %@.", "I need %@."),
            "family": ("Här är min %@.", "Here is my %@."),
            "freetime": ("Jag tycker om %@.", "I like %@."),
            "freetime_hobbies": ("Jag tycker om %@.", "I like %@."),
            "freetime_sports": ("Jag tränar %@.", "I train %@."),
            "freetime_music": ("Jag tycker om %@.", "I like %@."),
            "weather": ("Idag är det %@.", "Today it is %@."),
            "shopping": ("Jag vill köpa %@.", "I want to buy %@."),
            "restaurant": ("Jag vill beställa %@.", "I want to order %@."),
            "clothing": ("Jag har på mig %@.", "I am wearing %@."),
            "colors": ("%@ är en fin färg.", "%@ is a nice color."),
            "time": ("Klockan är %@.", "The time is %@."),
            "home": ("Jag har en %@ hemma.", "I have a %@ at home."),
        ]

        // Special-case exact word overrides for more natural sentences
        let overrides: [String: LessonSentence] = [
            "greetings|hej": LessonSentence(swedish: "Hej!", english: "Hello!"),
            "greetings|hej då": LessonSentence(swedish: "Hej då!", english: "Goodbye!"),
            "greetings|tack": LessonSentence(swedish: "Tack!", english: "Thank you!"),
            "travel|väster": LessonSentence(swedish: "Sväng till vänster.", english: "Turn left."),
            "travel|höger": LessonSentence(swedish: "Sväng till höger.", english: "Turn right."),
            "travel|rakt fram": LessonSentence(swedish: "Gå rakt fram.", english: "Go straight ahead."),
            "travel|hjälp": LessonSentence(swedish: "Hjälp mig, tack.", english: "Please help me."),
            "family|barn": LessonSentence(swedish: "Här är mitt barn.", english: "Here is my child."),
            "freetime_hobbies|trädgård": LessonSentence(swedish: "Jag sköter trädgården.", english: "I take care of the garden."),
            "freetime_sports|skidor": LessonSentence(swedish: "Jag åker skidor.", english: "I go skiing."),
            "freetime_sports|gym": LessonSentence(swedish: "Jag tränar på gym.", english: "I work out at the gym."),
            "freetime_music|musik": LessonSentence(swedish: "Jag lyssnar på musik.", english: "I listen to music."),
        ]

        // Check exact overrides first
        let overrideKey = "\(word.themeID)|\(key)"
        if let override = overrides[overrideKey] {
            return override
        }

        // Use template if available
        if let (swedishTemplate, englishTemplate) = templates[word.themeID] {
            return LessonSentence(
                swedish: String(format: swedishTemplate, word.swedish.capitalized),
                english: String(format: englishTemplate, english.capitalized)
            )
        }

        // Fallback
        return activitySentence(swedish: swedish, english: english)
    }

    private func activitySentence(swedish: String, english: String) -> LessonSentence {
        if english.hasPrefix("to ") {
            let action = String(english.dropFirst(3))
            return LessonSentence(swedish: "Jag gillar att \(swedish).", english: "I like to \(action).")
        }
        return LessonSentence(swedish: "Jag gillar \(swedish).", english: "I like \(english).")
    }
}

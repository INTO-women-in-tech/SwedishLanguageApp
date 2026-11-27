import Foundation
import SwiftData

enum LessonTaskType: String, CaseIterable, Sendable {
    case selection
    case listening
    case translation
    case sentenceBuilding

    var title: String {
        switch self {
        case .selection: "Choose the meaning"
        case .listening: "Listen and choose"
        case .translation: "Translate to Swedish"
        case .sentenceBuilding: "Build the sentence"
        }
    }

    var symbol: String {
        switch self {
        case .selection: "list.bullet"
        case .listening: "ear"
        case .translation: "character.bubble"
        case .sentenceBuilding: "rectangle.split.3x1"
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
            questionTypes = [.selection, .listening, .selection, .listening]
        case 2:
            questionTypes = [.selection, .listening, .translation, .selection, .listening]
        case 3:
            questionTypes = [.selection, .listening, .translation, .sentenceBuilding]
        default:
            questionTypes = [.listening, .translation, .sentenceBuilding, .selection]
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

        return LessonUnit(
            title: title,
            themeID: themeID,
            level: level,
            questions: questions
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

        switch word.themeID {
        case "greetings":
            return LessonSentence(swedish: "Jag säger \(swedish).", english: "I say \(english).")
        case "numbers":
            return LessonSentence(swedish: "Jag räknar till \(swedish).", english: "I count to \(english).")
        case "food":
            switch key {
            case "kaffe", "te", "vatten":
                return LessonSentence(swedish: "Jag dricker \(swedish).", english: "I drink \(english).")
            case "fika":
                return LessonSentence(swedish: "Vi tar en fika.", english: "We take a coffee break.")
            case "meny":
                return LessonSentence(swedish: "Jag läser menyn.", english: "I read the menu.")
            case "notan":
                return LessonSentence(swedish: "Kan jag få notan?", english: "Can I have the bill?")
            default:
                return LessonSentence(swedish: "Jag äter \(swedish).", english: "I eat \(english).")
            }
        case "travel":
            switch key {
            case "vanster":
                return LessonSentence(swedish: "Sväng till vänster.", english: "Turn left.")
            case "hoger":
                return LessonSentence(swedish: "Sväng till höger.", english: "Turn right.")
            case "rakt fram":
                return LessonSentence(swedish: "Gå rakt fram.", english: "Go straight ahead.")
            case "hjalp":
                return LessonSentence(swedish: "Hjälp mig, tack.", english: "Please help me.")
            case "tag", "buss":
                return LessonSentence(swedish: "Jag åker med \(swedish).", english: "I travel by \(english).")
            case "flygplats":
                return LessonSentence(swedish: "Var ligger flygplatsen?", english: "Where is the airport?")
            case "hotell":
                return LessonSentence(swedish: "Var ligger hotellet?", english: "Where is the hotel?")
            case "karta":
                return LessonSentence(swedish: "Har du en karta?", english: "Do you have a map?")
            case "biljett":
                return LessonSentence(swedish: "Jag behöver en biljett.", english: "I need a ticket.")
            default:
                return LessonSentence(swedish: "Jag reser till \(swedish).", english: "I travel to \(english).")
            }
        case "family":
            if key == "barn" {
                return LessonSentence(swedish: "Här är mitt barn.", english: "Here is my child.")
            }
            return LessonSentence(swedish: "Här är min \(swedish).", english: "Here is my \(english).")
        case "freetime_hobbies":
            if key == "tradgard" {
                return LessonSentence(swedish: "Jag sköter trädgården.", english: "I take care of the garden.")
            }
            return activitySentence(swedish: swedish, english: english)
        case "freetime_sports":
            switch key {
            case "fotboll", "tennis":
                return LessonSentence(swedish: "Jag spelar \(swedish).", english: "I play \(english).")
            case "skidor":
                return LessonSentence(swedish: "Jag åker skidor.", english: "I go skiing.")
            case "gym":
                return LessonSentence(swedish: "Jag tränar på gym.", english: "I work out at the gym.")
            default:
                return activitySentence(swedish: swedish, english: english)
            }
        case "freetime_music":
            switch key {
            case "musik":
                return LessonSentence(swedish: "Jag lyssnar på musik.", english: "I listen to music.")
            case "gitarr", "piano":
                return LessonSentence(swedish: "Jag spelar \(swedish).", english: "I play the \(english).")
            case "konst":
                return LessonSentence(swedish: "Jag tycker om konst.", english: "I enjoy art.")
            case "teater":
                return LessonSentence(swedish: "Jag går på teater.", english: "I go to the theatre.")
            case "konsert":
                return LessonSentence(swedish: "Jag går på konsert.", english: "I go to a concert.")
            case "melodin":
                return LessonSentence(swedish: "Jag kan melodin.", english: "I know the melody.")
            default:
                return activitySentence(swedish: swedish, english: english)
            }
        default:
            switch key {
            case "fritid":
                return LessonSentence(swedish: "Jag har fritid idag.", english: "I have free time today.")
            case "hobby":
                return LessonSentence(swedish: "Jag har en hobby.", english: "I have a hobby.")
            case "film":
                return LessonSentence(swedish: "Jag tittar på film.", english: "I watch a movie.")
            case "spel":
                return LessonSentence(swedish: "Jag spelar spel.", english: "I play games.")
            case "laga mat":
                return LessonSentence(swedish: "Jag gillar att laga mat.", english: "I like cooking.")
            default:
                return activitySentence(swedish: swedish, english: english)
            }
        }
    }

    private func activitySentence(swedish: String, english: String) -> LessonSentence {
        if english.hasPrefix("to ") {
            let action = String(english.dropFirst(3))
            return LessonSentence(swedish: "Jag gillar att \(swedish).", english: "I like to \(action).")
        }
        return LessonSentence(swedish: "Jag gillar \(swedish).", english: "I like \(english).")
    }
}

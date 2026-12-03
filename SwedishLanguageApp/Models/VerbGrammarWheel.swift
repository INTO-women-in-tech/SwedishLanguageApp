import Foundation
import Observation
import SwiftUI

enum VerbTense: String, CaseIterable, Identifiable, Codable {
    case infinitiv
    case presens
    case preteritum
    case supinum
    case perfekt
    case pluskvamperfekt

    var id: String { rawValue }

    var index: Int {
        Self.allCases.firstIndex(of: self) ?? 0
    }

    var swedishTitle: String {
        switch self {
        case .infinitiv: "Infinitiv"
        case .presens: "Presens"
        case .preteritum: "Preteritum"
        case .supinum: "Supinum"
        case .perfekt: "Perfekt"
        case .pluskvamperfekt: "Pluskvamperfekt"
        }
    }

    var shortWheelTitle: String {
        switch self {
        case .infinitiv: "Infinitiv"
        case .presens: "Presens"
        case .preteritum: "Preteritum"
        case .supinum: "Supinum"
        case .perfekt: "Perfekt"
        case .pluskvamperfekt: "Pluskvam."
        }
    }

    var englishTitle: String {
        switch self {
        case .infinitiv: "Infinitive"
        case .presens: "Present"
        case .preteritum: "Past"
        case .supinum: "Supine"
        case .perfekt: "Present Perfect"
        case .pluskvamperfekt: "Past Perfect"
        }
    }

    var patternHint: String {
        switch self {
        case .infinitiv: "att + base verb"
        case .presens: "happening now or regularly"
        case .preteritum: "completed action in the past"
        case .supinum: "used after har or hade"
        case .perfekt: "har + supinum"
        case .pluskvamperfekt: "hade + supinum"
        }
    }

    var explanation: String {
        switch self {
        case .infinitiv:
            "The dictionary form of the verb, often introduced with att (to) or used directly after modal verbs like kan, vill, and ska."
        case .presens:
            "Used for actions happening right now, habits, and general truths. In Swedish, presens is the same for every subject."
        case .preteritum:
            "Describes a finished event at a specific time in the past, such as yesterday or last year."
        case .supinum:
            "A special Swedish verb form paired with har or hade to build the perfect and pluperfect tenses."
        case .perfekt:
            "Connects a past action to the present using har + supinum, similar to English “have/has done”."
        case .pluskvamperfekt:
            "Places one past action before another using hade + supinum, similar to English “had done”."
        }
    }

    var wedgeColor: Color {
        switch self {
        case .infinitiv: CozyTheme.forestMoss
        case .presens: CozyTheme.warmTerracotta
        case .preteritum: CozyTheme.honeyAmber
        case .supinum: CozyTheme.softOlive
        case .perfekt: CozyTheme.mutedClay
        case .pluskvamperfekt: Color(red: 0.44, green: 0.36, blue: 0.31)
        }
    }
}

enum VerbRegularity: String, CaseIterable, Identifiable, Codable, Hashable {
    case regular
    case irregular

    var id: String { rawValue }

    var title: String {
        switch self {
        case .regular: "Regular"
        case .irregular: "Irregular"
        }
    }
}

enum RegularVerbPattern: String, CaseIterable, Identifiable {
    case group1 = "Group 1 (-ar / -ade / -at)"
    case group2a = "Group 2a (-er / -de / -t)"
    case group2b = "Group 2b (-er / -te / -t)"
    case group3 = "Group 3 (-r / -dde / -tt)"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .group1: "Group 1 (-ar)"
        case .group2a: "Group 2a (-de)"
        case .group2b: "Group 2b (-te)"
        case .group3: "Group 3 (-dde)"
        }
    }

    func conjugate(infinitiv rawInfinitiv: String) -> (presens: String, preteritum: String, supinum: String) {
        let base = VerbWheelEntry.cleanedBaseInfinitive(rawInfinitiv)
        guard !base.isEmpty else { return ("", "", "") }

        switch self {
        case .group1:
            let stem = base.hasSuffix("a") ? base : "\(base)a"
            return ("\(stem)r", "\(stem)de", "\(stem)t")
        case .group2a:
            let stem = base.hasSuffix("a") ? String(base.dropLast()) : base
            let presens = (stem.hasSuffix("r") || stem.hasSuffix("l")) ? stem : "\(stem)er"
            return (presens, "\(stem)de", "\(stem)t")
        case .group2b:
            let stem = base.hasSuffix("a") ? String(base.dropLast()) : base
            return ("\(stem)er", "\(stem)te", "\(stem)t")
        case .group3:
            return ("\(base)r", "\(base)dde", "\(base)tt")
        }
    }
}

struct VerbExampleSentence: Codable, Hashable {
    let swedish: String
    let english: String
}

struct VerbWheelEntry: Identifiable, Codable, Hashable {
    let id: String
    let infinitiv: String
    let english: String
    let presens: String
    let preteritum: String
    let supinum: String
    let regularity: VerbRegularity
    let groupHint: String
    let isCustom: Bool
    let examples: [String: VerbExampleSentence]

    init(
        id: String? = nil,
        infinitiv: String,
        english: String,
        presens: String,
        preteritum: String,
        supinum: String,
        regularity: VerbRegularity,
        groupHint: String,
        isCustom: Bool = false,
        examples: [VerbTense: VerbExampleSentence] = [:]
    ) {
        let cleanedInfinitiv = Self.cleanedBaseInfinitive(infinitiv)
        self.id = id ?? (isCustom ? "custom-\(UUID().uuidString)" : cleanedInfinitiv.lowercased())
        self.infinitiv = cleanedInfinitiv
        self.english = english.trimmingCharacters(in: .whitespacesAndNewlines)
        self.presens = presens.trimmingCharacters(in: .whitespacesAndNewlines)
        self.preteritum = preteritum.trimmingCharacters(in: .whitespacesAndNewlines)
        self.supinum = supinum.trimmingCharacters(in: .whitespacesAndNewlines)
        self.regularity = regularity
        self.groupHint = groupHint
        self.isCustom = isCustom
        self.examples = Dictionary(uniqueKeysWithValues: examples.map { ($0.key.rawValue, $0.value) })
    }

    static func cleanedBaseInfinitive(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("att ") {
            return String(trimmed.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return trimmed
    }

    var infinitiveWithParticle: String {
        "att \(infinitiv)"
    }

    var perfekt: String {
        "har \(supinum)"
    }

    var pluskvamperfekt: String {
        "hade \(supinum)"
    }

    func form(for tense: VerbTense) -> String {
        switch tense {
        case .infinitiv: infinitiveWithParticle
        case .presens: presens
        case .preteritum: preteritum
        case .supinum: supinum
        case .perfekt: perfekt
        case .pluskvamperfekt: pluskvamperfekt
        }
    }

    func spokenForm(for tense: VerbTense) -> String {
        form(for: tense)
    }

    func example(for tense: VerbTense) -> VerbExampleSentence {
        if let customExample = examples[tense.rawValue] {
            return customExample
        }

        switch tense {
        case .infinitiv:
            return VerbExampleSentence(
                swedish: "Jag vill \(infinitiv) idag.",
                english: "I want \(englishPhraseForExample) today."
            )
        case .presens:
            return VerbExampleSentence(
                swedish: "Jag \(presens) nu.",
                english: "Present tense: \(presens) (\(english))."
            )
        case .preteritum:
            return VerbExampleSentence(
                swedish: "Igår \(preteritum) jag.",
                english: "Past tense: \(preteritum) (\(english))."
            )
        case .supinum:
            return VerbExampleSentence(
                swedish: "Supinumformen är \(supinum) (efter har/hade).",
                english: "The supine form is \(supinum) (used after har/hade)."
            )
        case .perfekt:
            return VerbExampleSentence(
                swedish: "Jag \(perfekt) redan.",
                english: "I have already used “\(perfekt)”."
            )
        case .pluskvamperfekt:
            return VerbExampleSentence(
                swedish: "Jag \(pluskvamperfekt) innan dess.",
                english: "I had used “\(pluskvamperfekt)” before then."
            )
        }
    }

    private var englishPhraseForExample: String {
        let lower = english.lowercased()
        return lower.hasPrefix("to ") ? lower : "to \(lower)"
    }
}

extension VerbWheelEntry {
    static let starterVerbs: [VerbWheelEntry] = [
        // Most common irregular verbs
        VerbWheelEntry(
            infinitiv: "vara",
            english: "to be",
            presens: "är",
            preteritum: "var",
            supinum: "varit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Det är skönt att vara hemma.", english: "It is nice to be home."),
                .presens: VerbExampleSentence(swedish: "Jag är i Stockholm idag.", english: "I am in Stockholm today."),
                .preteritum: VerbExampleSentence(swedish: "Vi var på café igår.", english: "We were at a café yesterday."),
                .supinum: VerbExampleSentence(swedish: "Hon har varit här länge.", english: "She has been here a long time."),
                .perfekt: VerbExampleSentence(swedish: "Jag har varit i Sverige.", english: "I have been to Sweden."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "Jag hade aldrig varit där förut.", english: "I had never been there before.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "ha",
            english: "to have",
            presens: "har",
            preteritum: "hade",
            supinum: "haft",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Vi ska ha fika snart.", english: "We are going to have fika soon."),
                .presens: VerbExampleSentence(swedish: "Jag har en svensk bok.", english: "I have a Swedish book."),
                .preteritum: VerbExampleSentence(swedish: "De hade mycket att göra.", english: "They had a lot to do."),
                .supinum: VerbExampleSentence(swedish: "Vi har haft en fin dag.", english: "We have had a lovely day."),
                .perfekt: VerbExampleSentence(swedish: "Hon har haft semester i juli.", english: "She has had vacation in July."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "Han hade redan haft lunch.", english: "He had already had lunch.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "göra",
            english: "to do / make",
            presens: "gör",
            preteritum: "gjorde",
            supinum: "gjort",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Vad vill du göra ikväll?", english: "What do you want to do tonight?"),
                .presens: VerbExampleSentence(swedish: "Hon gör kaffe i köket.", english: "She is making coffee in the kitchen."),
                .preteritum: VerbExampleSentence(swedish: "Jag gjorde middag igår.", english: "I made dinner yesterday."),
                .supinum: VerbExampleSentence(swedish: "Du har gjort ett bra jobb.", english: "You have done a good job."),
                .perfekt: VerbExampleSentence(swedish: "Vi har gjort allt klart.", english: "We have made everything ready."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "De hade gjort en plan innan mötet.", english: "They had made a plan before the meeting.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "gå",
            english: "to go / walk",
            presens: "går",
            preteritum: "gick",
            supinum: "gått",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Vi kan gå till parken.", english: "We can walk to the park."),
                .presens: VerbExampleSentence(swedish: "Bussen går klockan åtta.", english: "The bus leaves at eight o'clock."),
                .preteritum: VerbExampleSentence(swedish: "Hon gick hem tidigt.", english: "She walked home early."),
                .supinum: VerbExampleSentence(swedish: "Tiden har gått så fort.", english: "Time has gone by so fast."),
                .perfekt: VerbExampleSentence(swedish: "De har gått till skolan.", english: "They have walked to school."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "Han hade redan gått när jag kom.", english: "He had already left when I arrived.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "komma",
            english: "to come",
            presens: "kommer",
            preteritum: "kom",
            supinum: "kommit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Kan du komma imorgon?", english: "Can you come tomorrow?"),
                .presens: VerbExampleSentence(swedish: "Tåget kommer om fem minuter.", english: "The train arrives in five minutes."),
                .preteritum: VerbExampleSentence(swedish: "Vännerna kom på besök.", english: "The friends came to visit."),
                .supinum: VerbExampleSentence(swedish: "Våren har äntligen kommit.", english: "Spring has finally arrived."),
                .perfekt: VerbExampleSentence(swedish: "Hon har kommit fram nu.", english: "She has arrived now."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "Brevbäraren hade redan kommit.", english: "The mail carrier had already come.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "säga",
            english: "to say",
            presens: "säger",
            preteritum: "sa",
            supinum: "sagt",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Jag ville säga tack.", english: "I wanted to say thank you."),
                .presens: VerbExampleSentence(swedish: "Vad säger hon?", english: "What is she saying?"),
                .preteritum: VerbExampleSentence(swedish: "Han sa god morgon.", english: "He said good morning."),
                .supinum: VerbExampleSentence(swedish: "Jag har sagt det förut.", english: "I have said that before."),
                .perfekt: VerbExampleSentence(swedish: "Hon har sagt att hon kommer.", english: "She has said that she is coming."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "De hade redan sagt hejdå.", english: "They had already said goodbye.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "se",
            english: "to see",
            presens: "ser",
            preteritum: "såg",
            supinum: "sett",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "ta",
            english: "to take",
            presens: "tar",
            preteritum: "tog",
            supinum: "tagit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "få",
            english: "to get / may",
            presens: "får",
            preteritum: "fick",
            supinum: "fått",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "ge",
            english: "to give",
            presens: "ger",
            preteritum: "gav",
            supinum: "gett",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "veta",
            english: "to know (a fact)",
            presens: "vet",
            preteritum: "visste",
            supinum: "vetat",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "kunna",
            english: "can / be able to",
            presens: "kan",
            preteritum: "kunde",
            supinum: "kunnat",
            regularity: .irregular,
            groupHint: "Irregular (Modal)"
        ),
        VerbWheelEntry(
            infinitiv: "vilja",
            english: "to want",
            presens: "vill",
            preteritum: "ville",
            supinum: "velat",
            regularity: .irregular,
            groupHint: "Irregular (Modal)"
        ),
        VerbWheelEntry(
            infinitiv: "bli",
            english: "to become",
            presens: "blir",
            preteritum: "blev",
            supinum: "blivit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "äta",
            english: "to eat",
            presens: "äter",
            preteritum: "åt",
            supinum: "ätit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Det är dags att äta middag.", english: "It is time to eat dinner."),
                .presens: VerbExampleSentence(swedish: "Vi äter kanelbullar idag.", english: "We are eating cinnamon buns today."),
                .preteritum: VerbExampleSentence(swedish: "Jag åt frukost klockan sju.", english: "I ate breakfast at seven."),
                .supinum: VerbExampleSentence(swedish: "Har du redan ätit?", english: "Have you eaten already?"),
                .perfekt: VerbExampleSentence(swedish: "Vi har ätit gott.", english: "We have eaten well."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "Hon hade ätit innan filmen började.", english: "She had eaten before the film started.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "dricka",
            english: "to drink",
            presens: "dricker",
            preteritum: "drack",
            supinum: "druckit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "skriva",
            english: "to write",
            presens: "skriver",
            preteritum: "skrev",
            supinum: "skrivit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "sova",
            english: "to sleep",
            presens: "sover",
            preteritum: "sov",
            supinum: "sovit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "springa",
            english: "to run",
            presens: "springer",
            preteritum: "sprang",
            supinum: "sprungit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "sjunga",
            english: "to sing",
            presens: "sjunger",
            preteritum: "sjöng",
            supinum: "sjungit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "stå",
            english: "to stand",
            presens: "står",
            preteritum: "stod",
            supinum: "stått",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "sitta",
            english: "to sit",
            presens: "sitter",
            preteritum: "satt",
            supinum: "suttit",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),
        VerbWheelEntry(
            infinitiv: "förstå",
            english: "to understand",
            presens: "förstår",
            preteritum: "förstod",
            supinum: "förstått",
            regularity: .irregular,
            groupHint: "Irregular (Group 4)"
        ),

        // Most common regular verbs (Groups 1, 2a, 2b, 3)
        VerbWheelEntry(
            infinitiv: "prata",
            english: "to talk",
            presens: "pratar",
            preteritum: "pratade",
            supinum: "pratat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Jag vill prata svenska med dig.", english: "I want to talk Swedish with you."),
                .presens: VerbExampleSentence(swedish: "Vi pratar varje morgon.", english: "We talk every morning."),
                .preteritum: VerbExampleSentence(swedish: "De pratade i en timme.", english: "They talked for an hour."),
                .supinum: VerbExampleSentence(swedish: "Vi har pratat om resan.", english: "We have talked about the trip."),
                .perfekt: VerbExampleSentence(swedish: "Jag har pratat med min lärare.", english: "I have spoken with my teacher."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "Hon hade pratat med honom dagen innan.", english: "She had talked with him the day before.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "tala",
            english: "to speak",
            presens: "talar",
            preteritum: "talade",
            supinum: "talat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)"
        ),
        VerbWheelEntry(
            infinitiv: "arbeta",
            english: "to work",
            presens: "arbetar",
            preteritum: "arbetade",
            supinum: "arbetat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)"
        ),
        VerbWheelEntry(
            infinitiv: "studera",
            english: "to study",
            presens: "studerar",
            preteritum: "studerade",
            supinum: "studerat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)"
        ),
        VerbWheelEntry(
            infinitiv: "fråga",
            english: "to ask",
            presens: "frågar",
            preteritum: "frågade",
            supinum: "frågat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)"
        ),
        VerbWheelEntry(
            infinitiv: "lyssna",
            english: "to listen",
            presens: "lyssnar",
            preteritum: "lyssnade",
            supinum: "lyssnat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)"
        ),
        VerbWheelEntry(
            infinitiv: "titta",
            english: "to look / watch",
            presens: "tittar",
            preteritum: "tittade",
            supinum: "tittat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)"
        ),
        VerbWheelEntry(
            infinitiv: "spela",
            english: "to play",
            presens: "spelar",
            preteritum: "spelade",
            supinum: "spelat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)"
        ),
        VerbWheelEntry(
            infinitiv: "älska",
            english: "to love",
            presens: "älskar",
            preteritum: "älskade",
            supinum: "älskat",
            regularity: .regular,
            groupHint: "Group 1 (-ar)"
        ),
        VerbWheelEntry(
            infinitiv: "behöva",
            english: "to need",
            presens: "behöver",
            preteritum: "behövde",
            supinum: "behövt",
            regularity: .regular,
            groupHint: "Group 2a (-de)"
        ),
        VerbWheelEntry(
            infinitiv: "lära",
            english: "to learn / teach",
            presens: "lär",
            preteritum: "lärde",
            supinum: "lärt",
            regularity: .regular,
            groupHint: "Group 2a (-de)"
        ),
        VerbWheelEntry(
            infinitiv: "höra",
            english: "to hear",
            presens: "hör",
            preteritum: "hörde",
            supinum: "hört",
            regularity: .regular,
            groupHint: "Group 2a (-de)"
        ),
        VerbWheelEntry(
            infinitiv: "köra",
            english: "to drive",
            presens: "kör",
            preteritum: "körde",
            supinum: "kört",
            regularity: .regular,
            groupHint: "Group 2a (-de)"
        ),
        VerbWheelEntry(
            infinitiv: "läsa",
            english: "to read",
            presens: "läser",
            preteritum: "läste",
            supinum: "läst",
            regularity: .regular,
            groupHint: "Group 2b (-te)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Jag gillar att läsa på kvällen.", english: "I like to read in the evening."),
                .presens: VerbExampleSentence(swedish: "Hon läser tidningen vid frukosten.", english: "She reads the newspaper at breakfast."),
                .preteritum: VerbExampleSentence(swedish: "Vi läste en kort historia igår.", english: "We read a short story yesterday."),
                .supinum: VerbExampleSentence(swedish: "Jag har läst tre kapitel.", english: "I have read three chapters."),
                .perfekt: VerbExampleSentence(swedish: "Har du läst den boken?", english: "Have you read that book?"),
                .pluskvamperfekt: VerbExampleSentence(swedish: "Han hade läst hela boken före resan.", english: "He had read the whole book before the trip.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "köpa",
            english: "to buy",
            presens: "köper",
            preteritum: "köpte",
            supinum: "köpt",
            regularity: .regular,
            groupHint: "Group 2b (-te)"
        ),
        VerbWheelEntry(
            infinitiv: "tycka",
            english: "to think / have an opinion",
            presens: "tycker",
            preteritum: "tyckte",
            supinum: "tyckt",
            regularity: .regular,
            groupHint: "Group 2b (-te)"
        ),
        VerbWheelEntry(
            infinitiv: "resa",
            english: "to travel",
            presens: "reser",
            preteritum: "reste",
            supinum: "rest",
            regularity: .regular,
            groupHint: "Group 2b (-te)"
        ),
        VerbWheelEntry(
            infinitiv: "bo",
            english: "to live / reside",
            presens: "bor",
            preteritum: "bodde",
            supinum: "bott",
            regularity: .regular,
            groupHint: "Group 3 (-dde)",
            examples: [
                .infinitiv: VerbExampleSentence(swedish: "Jag drömmer om att bo i Göteborg.", english: "I dream of living in Gothenburg."),
                .presens: VerbExampleSentence(swedish: "De bor i ett rött hus.", english: "They live in a red house."),
                .preteritum: VerbExampleSentence(swedish: "Vi bodde där i två år.", english: "We lived there for two years."),
                .supinum: VerbExampleSentence(swedish: "Hon har bott i Malmö sedan 2020.", english: "She has lived in Malmö since 2020."),
                .perfekt: VerbExampleSentence(swedish: "Jag har bott i Sverige i ett år.", english: "I have lived in Sweden for a year."),
                .pluskvamperfekt: VerbExampleSentence(swedish: "Han hade bott i Uppsala innan flytten.", english: "He had lived in Uppsala before the move.")
            ]
        ),
        VerbWheelEntry(
            infinitiv: "tro",
            english: "to believe",
            presens: "tror",
            preteritum: "trodde",
            supinum: "trott",
            regularity: .regular,
            groupHint: "Group 3 (-dde)"
        )
    ]
}

@MainActor
@Observable
final class VerbWheelStore {
    static let shared = VerbWheelStore()

    private enum Keys {
        static let customVerbs = "verbWheel.customVerbs.v1"
        static let selectedVerbID = "verbWheel.selectedVerbID.v1"
    }

    var customVerbs: [VerbWheelEntry] {
        didSet { persistCustomVerbs() }
    }

    var selectedVerbID: String {
        didSet {
            UserDefaults.standard.set(selectedVerbID, forKey: Keys.selectedVerbID)
        }
    }

    private init() {
        let loadedCustom: [VerbWheelEntry]
        if let data = UserDefaults.standard.data(forKey: Keys.customVerbs),
           let decoded = try? JSONDecoder().decode([VerbWheelEntry].self, from: data) {
            loadedCustom = decoded
        } else {
            loadedCustom = []
        }
        self.customVerbs = loadedCustom

        let storedSelection = UserDefaults.standard.string(forKey: Keys.selectedVerbID)
        let availableIDs = Set(loadedCustom.map(\.id) + VerbWheelEntry.starterVerbs.map(\.id))
        if let storedSelection, availableIDs.contains(storedSelection) {
            self.selectedVerbID = storedSelection
        } else {
            self.selectedVerbID = VerbWheelEntry.starterVerbs[0].id
        }
    }

    var allVerbs: [VerbWheelEntry] {
        customVerbs + VerbWheelEntry.starterVerbs
    }

    var selectedVerb: VerbWheelEntry {
        allVerbs.first { $0.id == selectedVerbID } ?? VerbWheelEntry.starterVerbs[0]
    }

    @discardableResult
    func addCustomVerb(
        infinitiv: String,
        english: String,
        presens: String,
        preteritum: String,
        supinum: String,
        regularity: VerbRegularity,
        groupHint: String? = nil
    ) -> VerbWheelEntry {
        let resolvedHint = groupHint ?? (regularity == .regular ? "Custom · Regular" : "Custom · Irregular")
        let entry = VerbWheelEntry(
            infinitiv: infinitiv,
            english: english,
            presens: presens,
            preteritum: preteritum,
            supinum: supinum,
            regularity: regularity,
            groupHint: resolvedHint,
            isCustom: true
        )
        customVerbs.insert(entry, at: 0)
        selectedVerbID = entry.id
        return entry
    }

    func deleteCustomVerb(id: String) {
        customVerbs.removeAll { $0.id == id }
        if selectedVerbID == id {
            selectedVerbID = allVerbs.first?.id ?? VerbWheelEntry.starterVerbs[0].id
        }
    }

    private func persistCustomVerbs() {
        guard let data = try? JSONEncoder().encode(customVerbs) else { return }
        UserDefaults.standard.set(data, forKey: Keys.customVerbs)
    }
}

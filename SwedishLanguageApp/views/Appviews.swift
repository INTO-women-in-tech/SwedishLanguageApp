import SwiftUI
import SwiftData
import UIKit
import Foundation
import AVFoundation
import FoundationModels

// MARK: - SWEDISH SPEECH SERVICE
@MainActor
final class SwedishSpeechService {
    static let shared = SwedishSpeechService()

    private init() {}

    func speak(_ text: String, language: String = "sv") {
        SupertonicCallSpeaker.shared.speak(text, language: language)
    }
}

// MARK: - SPEAK BUTTON
/// A small speaker icon button that pronounces the given Swedish text.
struct SpeakButton: View {
    let text: String
    var language = "sv"
    @State private var isAnimating = false

    var body: some View {
        Button {
            SwedishSpeechService.shared.speak(text, language: language)
            withAnimation(.easeOut(duration: 0.15)) { isAnimating = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                withAnimation(.easeIn(duration: 0.15)) { isAnimating = false }
            }
        } label: {
            Image(systemName: "speaker.wave.2.fill")
                .font(.system(size: 18, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(CozyTheme.forestMoss)
                .scaleEffect(isAnimating ? 1.2 : 1.0)
                .frame(width: 44, height: 44)
                .background(CozyTheme.linenCream, in: Circle())
                .overlay(Circle().strokeBorder(CozyTheme.surfaceOutline))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(language == "sv" ? "Play Swedish pronunciation" : "Play English pronunciation")
    }
}

// MARK: - WARM & COZY THEME
struct CozyTheme {
    private static func adaptiveColor(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    // Scandinavian colors adapt while preserving the app's warm palette.
    static let warmOat = adaptiveColor(
        light: UIColor(red: 0.97, green: 0.95, blue: 0.91, alpha: 1),
        dark: UIColor(red: 0.11, green: 0.12, blue: 0.11, alpha: 1)
    )
    static let linenCream = adaptiveColor(
        light: UIColor(red: 0.99, green: 0.97, blue: 0.94, alpha: 1),
        dark: UIColor(red: 0.16, green: 0.17, blue: 0.15, alpha: 1)
    )
    static let toastedAlmond = adaptiveColor(
        light: UIColor(red: 0.92, green: 0.86, blue: 0.79, alpha: 1),
        dark: UIColor(red: 0.27, green: 0.28, blue: 0.25, alpha: 1)
    )
    static let honeyAmber = adaptiveColor(
        light: UIColor(red: 0.94, green: 0.80, blue: 0.62, alpha: 1),
        dark: UIColor(red: 0.65, green: 0.46, blue: 0.24, alpha: 1)
    )
    static let warmTerracotta = adaptiveColor(
        light: UIColor(red: 0.78, green: 0.48, blue: 0.38, alpha: 1),
        dark: UIColor(red: 0.84, green: 0.54, blue: 0.43, alpha: 1)
    )
    static let forestMoss = adaptiveColor(
        light: UIColor(red: 0.32, green: 0.44, blue: 0.34, alpha: 1),
        dark: UIColor(red: 0.34, green: 0.48, blue: 0.37, alpha: 1)
    )
    static let softOlive = adaptiveColor(
        light: UIColor(red: 0.52, green: 0.62, blue: 0.50, alpha: 1),
        dark: UIColor(red: 0.58, green: 0.68, blue: 0.52, alpha: 1)
    )
    static let mutedClay = adaptiveColor(
        light: UIColor(red: 0.88, green: 0.76, blue: 0.70, alpha: 1),
        dark: UIColor(red: 0.38, green: 0.31, blue: 0.28, alpha: 1)
    )
    static let surface = adaptiveColor(
        light: UIColor(red: 0.99, green: 0.97, blue: 0.94, alpha: 1),
        dark: UIColor(red: 0.16, green: 0.17, blue: 0.15, alpha: 1)
    )
    static let surfaceOutline = adaptiveColor(
        light: UIColor(red: 0.92, green: 0.86, blue: 0.79, alpha: 0.8),
        dark: UIColor(red: 0.27, green: 0.28, blue: 0.25, alpha: 1)
    )
    static let quickTranslateInput = adaptiveColor(
        light: UIColor(red: 0.97, green: 0.95, blue: 0.91, alpha: 1),
        dark: UIColor(red: 0.105, green: 0.115, blue: 0.105, alpha: 1)
    )
    static let espressoBrown = adaptiveColor(
        light: UIColor(red: 0.16, green: 0.13, blue: 0.11, alpha: 1),
        dark: UIColor(red: 0.94, green: 0.92, blue: 0.87, alpha: 1)
    )
    static let warmCharcoal = adaptiveColor(
        light: UIColor(red: 0.28, green: 0.24, blue: 0.21, alpha: 1),
        dark: UIColor(red: 0.82, green: 0.80, blue: 0.75, alpha: 1)
    )
    static let mutedCocoa = adaptiveColor(
        light: UIColor(red: 0.48, green: 0.42, blue: 0.38, alpha: 1),
        dark: UIColor(red: 0.69, green: 0.66, blue: 0.61, alpha: 1)
    )
}

struct CozyNavigationTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 27, weight: .bold, design: .rounded))
            .tracking(-0.35)
            .foregroundStyle(CozyTheme.espressoBrown)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct HeaderView<TrailingContent: View>: View {
    let title: String
    @ViewBuilder let trailingContent: TrailingContent

    init(title: String, @ViewBuilder trailingContent: () -> TrailingContent) {
        self.title = title
        self.trailingContent = trailingContent()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                CozyNavigationTitle(title: title)
                    .layoutPriority(1)
                trailingContent
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 14)
        }
        .background(CozyTheme.surface.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CozyTheme.surfaceOutline)
                .frame(height: 1)
        }
        .shadow(color: CozyTheme.espressoBrown.opacity(0.035), radius: 7, x: 0, y: 3)
    }
}

struct ProfileNavigationButton: View {
    var body: some View {
        NavigationLink {
            ProfileView()
        } label: {
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 22, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(CozyTheme.forestMoss)
                .frame(width: 42, height: 42)
                .background(CozyTheme.forestMoss.opacity(0.10), in: Circle())
                .overlay(Circle().strokeBorder(CozyTheme.surfaceOutline))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open profile")
    }
}

extension Color {
    static let cozyBackground  = CozyTheme.warmOat
    static let cozyEspresso    = CozyTheme.espressoBrown
    static let cozyCocoa       = CozyTheme.mutedCocoa
    static let cozyOlive       = CozyTheme.forestMoss
    static let cozyTerracotta  = CozyTheme.warmTerracotta
}

// MARK: - COZY BACKGROUND WITH MARGINAL BOTANICAL ACCENTS
/// A warm, gentle sun-drenched Scandinavian backdrop.
struct AppBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    CozyTheme.linenCream,
                    CozyTheme.warmOat,
                    CozyTheme.linenCream.opacity(0.96)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [CozyTheme.honeyAmber.opacity(0.24), .clear],
                center: .topTrailing,
                startRadius: 8,
                endRadius: 460
            )
            CozyBotanicalsArt()
                .opacity(0.78)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

struct CozyBotanicalsArt: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height

            drawSprig(
                context: &context,
                stem: [
                    CGPoint(x: w * 0.96, y: h * 0.04),
                    CGPoint(x: w * 0.91, y: h * 0.09),
                    CGPoint(x: w * 0.83, y: h * 0.16),
                    CGPoint(x: w * 0.76, y: h * 0.24)
                ],
                leaves: [
                    (0.12, -1, 0.075), (0.28, 1, 0.082),
                    (0.44, -1, 0.070), (0.60, 1, 0.078),
                    (0.76, -1, 0.064), (0.90, 1, 0.068)
                ],
                color: CozyTheme.softOlive.opacity(0.18),
                size: size
            )

            drawSprig(
                context: &context,
                stem: [
                    CGPoint(x: w * 0.04, y: h * 0.96),
                    CGPoint(x: w * 0.09, y: h * 0.90),
                    CGPoint(x: w * 0.17, y: h * 0.82),
                    CGPoint(x: w * 0.25, y: h * 0.75)
                ],
                leaves: [
                    (0.10, 1, 0.064), (0.27, -1, 0.073),
                    (0.44, 1, 0.068), (0.61, -1, 0.078),
                    (0.78, 1, 0.066), (0.92, -1, 0.060)
                ],
                color: CozyTheme.warmTerracotta.opacity(0.12),
                size: size
            )
        }
        .allowsHitTesting(false)
    }

    private func drawSprig(
        context: inout GraphicsContext,
        stem: [CGPoint],
        leaves: [(CGFloat, CGFloat, CGFloat)],
        color: Color,
        size: CGSize
    ) {
        guard stem.count == 4 else { return }
        var branch = Path()
        branch.move(to: stem[0])
        branch.addCurve(to: stem[3], control1: stem[1], control2: stem[2])
        context.stroke(branch, with: .color(color.opacity(0.85)),
                       style: StrokeStyle(lineWidth: 1.8, lineCap: .round))

        for (fraction, side, leafWidth) in leaves {
            let point = cubicPoint(stem, at: fraction)
            let tangent = cubicTangent(stem, at: fraction)
            let length = hypot(tangent.x, tangent.y)
            guard length > 0 else { continue }
            let normal = CGPoint(x: -tangent.y / length * side, y: tangent.x / length * side)
            let leafLength = size.width * leafWidth
            let tip = CGPoint(
                x: point.x + normal.x * leafLength + tangent.x / length * leafLength * 0.22,
                y: point.y + normal.y * leafLength + tangent.y / length * leafLength * 0.22
            )
            context.fill(organicLeaf(from: point, to: tip, width: leafLength * 0.66),
                         with: .color(color))
            var vein = Path()
            vein.move(to: point)
            vein.addLine(to: tip)
            context.stroke(vein, with: .color(CozyTheme.linenCream.opacity(0.56)),
                           style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
        }
    }

    private func cubicPoint(_ points: [CGPoint], at t: CGFloat) -> CGPoint {
        let inverse = 1 - t
        let start = points[0]
        let control1 = points[1]
        let control2 = points[2]
        let end = points[3]
        return CGPoint(
            x: pow(inverse, 3) * start.x + 3 * pow(inverse, 2) * t * control1.x
                + 3 * inverse * pow(t, 2) * control2.x + pow(t, 3) * end.x,
            y: pow(inverse, 3) * start.y + 3 * pow(inverse, 2) * t * control1.y
                + 3 * inverse * pow(t, 2) * control2.y + pow(t, 3) * end.y
        )
    }

    private func cubicTangent(_ points: [CGPoint], at t: CGFloat) -> CGPoint {
        let inverse = 1 - t
        return CGPoint(
            x: 3 * pow(inverse, 2) * (points[1].x - points[0].x)
                + 6 * inverse * t * (points[2].x - points[1].x)
                + 3 * pow(t, 2) * (points[3].x - points[2].x),
            y: 3 * pow(inverse, 2) * (points[1].y - points[0].y)
                + 6 * inverse * t * (points[2].y - points[1].y)
                + 3 * pow(t, 2) * (points[3].y - points[2].y)
        )
    }

    private func organicLeaf(from start: CGPoint, to end: CGPoint, width: CGFloat) -> Path {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let len = hypot(dx, dy)
        guard len > 0 else { return Path() }
        let px = -(dy / len) * width * 0.5
        let py =  (dx / len) * width * 0.5
        let cp1 = CGPoint(x: start.x + dx * 0.38 + px, y: start.y + dy * 0.38 + py)
        let cp2 = CGPoint(x: start.x + dx * 0.38 - px, y: start.y + dy * 0.38 - py)
        var path = Path()
        path.move(to: start)
        path.addQuadCurve(to: end, control: cp1)
        path.addQuadCurve(to: start, control: cp2)
        path.closeSubpath()
        return path
    }
}

// MARK: - GRAMMAR TIP MODEL
struct GrammarTip: Identifiable {
    let id: String
    let title: String
    let rule: String
    let explanation: String
    let example: String
    let detailedExamples: [String]
    let iconName: String
    let accentColor: Color
}

extension GrammarTip {
    static let all: [GrammarTip] = [
        GrammarTip(
            id: "noun-genders",
            title: "Noun Genders",
            rule: "Swedish nouns are either common gender (en) or neuter (ett). Most nouns are common gender.",
            explanation: "Learn the article together with each noun because gender affects its indefinite article, definite ending, and the form of adjectives. There is no fully reliable rule for predicting a noun’s gender, so memorize it as a pair.",
            example: "en hund (a dog) · ett hus (a house)",
            detailedExamples: ["en bok → boken (a book → the book)", "ett äpple → äpplet (an apple → the apple)", "en stor hund · ett stort hus (a big dog · a big house)"],
            iconName: "textformat.abc",
            accentColor: CozyTheme.warmTerracotta
        ),
        GrammarTip(
            id: "definite-articles",
            title: "Definite Articles",
            rule: "Swedish often attaches “the” to the end of a noun.",
            explanation: "For a singular indefinite noun, use en or ett. To make it definite, usually add -en to an en noun and -et to an ett noun. If an adjective comes before a definite noun, Swedish normally adds a separate article as well.",
            example: "en hund → hunden · ett hus → huset",
            detailedExamples: ["en bil → bilen (a car → the car)", "ett bord → bordet (a table → the table)", "den röda bilen · det röda huset (the red car · the red house)"],
            iconName: "arrow.right.circle.fill",
            accentColor: CozyTheme.forestMoss
        ),
        GrammarTip(
            id: "verb-conjugation",
            title: "Verb Conjugation",
            rule: "Verbs use the same present-tense form with every subject.",
            explanation: "Unlike English, Swedish verbs do not add a special ending for I, you, or she. The infinitive often appears with att, while the present tense commonly ends in -r, though common verbs have other patterns.",
            example: "jag springer · du springer · hon springer",
            detailedExamples: ["att tala → talar (to speak → speak/speaks)", "jag bor · du bor · de bor (I/you/they live)", "att läsa → läser (to read → read/reads)"],
            iconName: "repeat.circle.fill",
            accentColor: CozyTheme.honeyAmber
        ),
        GrammarTip(
            id: "v2-word-order",
            title: "Word Order (V2 Rule)",
            rule: "In a main clause, the finite verb takes the second position.",
            explanation: "“Second position” means the verb follows the first clause element, which may be a subject, time phrase, or another element. When something other than the subject comes first, the subject usually moves after the verb.",
            example: "Jag åt pizza igår. · Igår åt jag pizza.",
            detailedExamples: ["Idag arbetar hon hemma. (Today she works at home.)", "På kvällen läser vi. (In the evening we read.)", "Nu kommer bussen. (Now the bus is coming.)"],
            iconName: "list.number",
            accentColor: CozyTheme.softOlive
        ),
        GrammarTip(
            id: "adjective-agreement",
            title: "Adjective Agreement",
            rule: "Adjectives change form to agree with the noun.",
            explanation: "With an indefinite en noun, the adjective usually has its base form. With an indefinite ett noun, many adjectives add -t. In a definite phrase, the adjective commonly ends in -a and comes after den, det, or de.",
            example: "en röd bil · ett rött hus · den röda bilen",
            detailedExamples: ["en fin dag · ett fint rum (a nice day · a nice room)", "den fina dagen · det fina rummet (the nice day · the nice room)", "fina blommor (nice flowers)"],
            iconName: "pencil.and.list.clipboard",
            accentColor: CozyTheme.mutedClay
        ),
        GrammarTip(
            id: "pitch-accent",
            title: "Pitch Accent",
            rule: "Swedish pitch and melody can distinguish words that are spelled alike.",
            explanation: "Swedish has two lexical pitch patterns, often called Accent 1 and Accent 2. The pattern varies by word and dialect. Beginners should first focus on hearing natural word stress and sentence melody; spelling does not mark these accents.",
            example: "anden can mean “the duck” or “the spirit” depending on pronunciation and context.",
            detailedExamples: ["Listen to a native recording rather than relying on spelling.", "Word and sentence melody vary across Swedish dialects.", "Use context as well as pitch when distinguishing homophones."],
            iconName: "waveform",
            accentColor: CozyTheme.warmTerracotta
        ),
        GrammarTip(
            id: "negation",
            title: "Negation with inte",
            rule: "In a main clause, inte usually comes after the finite verb.",
            explanation: "In a basic statement, place inte after the verb: subject + verb + inte. If a time phrase starts the sentence, V2 still places the verb second, and inte follows the subject. In subordinate clauses, inte usually comes before the finite verb.",
            example: "Jag förstår inte. (I don't understand.)",
            detailedExamples: ["Hon kommer inte idag. (She isn't coming today.)", "Idag kommer hon inte. (Today she isn't coming.)", "… eftersom hon inte kommer idag. (… because she isn't coming today.)"],
            iconName: "nosign",
            accentColor: CozyTheme.forestMoss
        ),
        GrammarTip(
            id: "plural-forms",
            title: "Plural Forms",
            rule: "Noun plurals use several patterns, so learn each noun’s plural form.",
            explanation: "Common plural endings include -or, -ar, -er, -n, and no ending. The ending depends on the noun; gender can offer clues but does not determine every plural. Definite plural nouns add another ending, often -na or -en.",
            example: "en flicka → flickor · en bil → bilar · ett äpple → äpplen",
            detailedExamples: ["en stol → stolar → stolarna (chair → chairs → the chairs)", "en student → studenter → studenterna", "ett hus → hus → husen"],
            iconName: "square.stack.3d.up.fill",
            accentColor: CozyTheme.honeyAmber
        ),
        GrammarTip(
            id: "questions",
            title: "Asking Questions",
            rule: "Yes/no questions often put the verb before the subject.",
            explanation: "For a yes/no question, move the finite verb in front of the subject. A question word such as vad, var, när, or varför usually comes first, followed by the verb and then the subject.",
            example: "Talar du svenska? (Do you speak Swedish?)",
            detailedExamples: ["Kommer bussen snart? (Is the bus coming soon?)", "Var bor du? (Where do you live?)", "Vad heter hon? (What is her name?)"],
            iconName: "questionmark.bubble.fill",
            accentColor: CozyTheme.softOlive
        ),
        GrammarTip(
            id: "past-tense",
            title: "Past Tense",
            rule: "Use the preterite for a completed event in the past.",
            explanation: "Many regular verbs form the preterite with -ade or -de, while others use -te. Some frequent verbs are irregular. The past-tense form is the same for every subject.",
            example: "Jag arbetade igår. (I worked yesterday.)",
            detailedExamples: ["att tala → talade (speak → spoke)", "att köpa → köpte (buy → bought)", "att gå → gick (go → went)"],
            iconName: "clock.arrow.circlepath",
            accentColor: CozyTheme.honeyAmber
        ),
        GrammarTip(
            id: "perfect-tense",
            title: "The Perfect Tense",
            rule: "Use har + supine for an action connected to the present.",
            explanation: "The perfect tense uses the present form of har followed by the verb’s supine. It often describes experience or a past event that matters now. Swedish choice between perfect and preterite is not identical to English in every context.",
            example: "Jag har läst boken. (I have read the book.)",
            detailedExamples: ["Vi har ätit. (We have eaten.)", "Hon har bott här i två år. (She has lived here for two years.)", "De har gått hem. (They have gone home.)"],
            iconName: "checkmark.circle",
            accentColor: CozyTheme.forestMoss
        ),
        GrammarTip(
            id: "subordinate-clauses",
            title: "Subordinate Clause Order",
            rule: "In many subordinate clauses, inte comes before the finite verb.",
            explanation: "A subordinate clause often begins with a conjunction such as att (that), eftersom (because), or när (when). Unlike a main clause, it does not use the same V2 inversion; a useful pattern is subject + inte + finite verb.",
            example: "Jag vet att hon inte kommer. (I know that she isn't coming.)",
            detailedExamples: ["… eftersom jag inte förstår. (… because I don't understand.)", "… när bussen inte går. (… when the bus isn't running.)", "Hon säger att de arbetar idag. (She says that they are working today.)"],
            iconName: "text.alignleft",
            accentColor: CozyTheme.mutedClay
        ),
        GrammarTip(
            id: "possessives",
            title: "Possessive Pronouns",
            rule: "Possessive words agree with the thing owned, not the owner.",
            explanation: "Min, mitt, and mina match the gender and number of the noun that follows. The same pattern appears with din/ditt/dina and sin/sitt/sina.",
            example: "min bil · mitt hus · mina böcker",
            detailedExamples: ["din hund · ditt äpple · dina vänner", "Hon läser sin bok. (She reads her own book.)", "Hon läser hennes bok. (She reads another female person's book.)"],
            iconName: "person.crop.circle.badge.checkmark",
            accentColor: CozyTheme.warmTerracotta
        ),
        GrammarTip(
            id: "modal-verbs",
            title: "Modal Verbs",
            rule: "Modal verbs are followed by an infinitive without att.",
            explanation: "Common modal verbs include kan (can), vill (want to), måste (must), and ska (will/shall). The modal verb carries tense and agrees with the subject only by its own fixed form; the next verb stays in the infinitive without att.",
            example: "Jag vill lära mig svenska. (I want to learn Swedish.)",
            detailedExamples: ["Du kan simma. (You can swim.)", "Vi måste gå nu. (We must go now.)", "De ska resa imorgon. (They are going to travel tomorrow.)"],
            iconName: "arrow.forward.circle",
            accentColor: CozyTheme.forestMoss
        ),
        GrammarTip(
            id: "prepositions",
            title: "Prepositions",
            rule: "Swedish prepositions often do not map one-to-one to English.",
            explanation: "Prepositions are best learned with the whole phrase because Swedish and English use different choices for place, time, and fixed expressions. Treat common combinations as vocabulary rather than translating each preposition literally.",
            example: "på måndag · i Sverige · hemma hos en vän",
            detailedExamples: ["på måndag (on Monday)", "i Sverige (in Sweden)", "Jag väntar på bussen. (I am waiting for the bus.)"],
            iconName: "mappin.and.ellipse",
            accentColor: CozyTheme.softOlive
        ),
    ]
}

// MARK: - VERB CONJUGATION MODEL
struct VerbConjugation {
    let infinitive: String
    let present: String
    let past: String
    let supine: String  // Used with 'har' for perfect tense
    let english: String
}

// MARK: - LESSON CATALOGUE
struct LessonCatalogue: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let iconName: String
    let accentColor: Color
    /// Optional subcategory IDs within this lesson for deeper vocabulary
    let subcategoryIDs: [String]
}

extension LessonCatalogue {
    static let all: [LessonCatalogue] = [
        LessonCatalogue(id: "greetings", title: "Greetings",    subtitle: "Say hello & goodbye",  iconName: "hand.wave.fill",      accentColor: CozyTheme.warmTerracotta, subcategoryIDs: []),
        LessonCatalogue(id: "numbers",   title: "Numbers",      subtitle: "Count 1–20",            iconName: "textformat.123",      accentColor: CozyTheme.forestMoss,    subcategoryIDs: []),
        LessonCatalogue(id: "food",      title: "Food & Drink", subtitle: "Fika & order food",     iconName: "cup.and.saucer.fill", accentColor: CozyTheme.honeyAmber,    subcategoryIDs: []),
        LessonCatalogue(id: "travel",    title: "Travel",       subtitle: "Get around Sweden",     iconName: "tram.fill",           accentColor: CozyTheme.forestMoss,    subcategoryIDs: []),
        LessonCatalogue(id: "family",    title: "Family",       subtitle: "Talk about loved ones", iconName: "person.2.fill",       accentColor: CozyTheme.warmTerracotta, subcategoryIDs: []),
        LessonCatalogue(
            id: "freetime",
            title: "Free Time",
            subtitle: "Hobbies, sports & leisure",
            iconName: "figure.outdoor.cycle",
            accentColor: CozyTheme.softOlive,
            subcategoryIDs: ["freetime_hobbies", "freetime_sports", "freetime_music"]
        ),
    ]

    static let subcategories: [LessonCatalogue] = [
        LessonCatalogue(id: "freetime_hobbies", title: "Hobbies",      subtitle: "Everyday pastimes",   iconName: "paintpalette.fill", accentColor: CozyTheme.softOlive,     subcategoryIDs: []),
        LessonCatalogue(id: "freetime_sports",  title: "Sports",       subtitle: "Active vocabulary",   iconName: "soccerball",        accentColor: CozyTheme.forestMoss,    subcategoryIDs: []),
        LessonCatalogue(id: "freetime_music",   title: "Music & Arts", subtitle: "Creative vocabulary", iconName: "music.note",        accentColor: CozyTheme.warmTerracotta, subcategoryIDs: []),
    ]
}

// MARK: - SEED DATA
extension SwedishWord {
    static func seedAll() -> [SwedishWord] {
        let greetings: [(String, String, String)] = [
            ("Hej",         "Hello",          "/hey/"),
            ("Hejdå",       "Goodbye",        "/hey-doh/"),
            ("God morgon",  "Good morning",   "/goo mor-on/"),
            ("God natt",    "Good night",     "/goo nat/"),
            ("Tack",        "Thank you",      "/tak/"),
            ("Varsågod",    "You're welcome", "/var-sho-good/"),
            ("Förlåt",      "Sorry",          "/fur-loht/"),
            ("Ja",          "Yes",            "/yah/"),
            ("Nej",         "No",             "/nay/"),
            ("Hur mår du?", "How are you?",   "/hur mor doo/"),
        ]
        let numbers: [(String, String, String)] = [
            ("Ett",    "One",     "/et/"),
            ("Två",    "Two",     "/tvoh/"),
            ("Tre",    "Three",   "/treh/"),
            ("Fyra",   "Four",    "/fye-rah/"),
            ("Fem",    "Five",    "/fem/"),
            ("Sex",    "Six",     "/sex/"),
            ("Sju",    "Seven",   "/shoo/"),
            ("Åtta",   "Eight",   "/ot-ah/"),
            ("Nio",    "Nine",    "/nee-oh/"),
            ("Tio",    "Ten",     "/tee-oh/"),
            ("Elva",   "Eleven",  "/el-vah/"),
            ("Tolv",   "Twelve",  "/tolv/"),
            ("Tretton", "Thirteen", "/tret-ton/"),
            ("Fjorton", "Fourteen", "/fyoo-ton/"),
            ("Femton", "Fifteen", "/fem-ton/"),
            ("Sexton", "Sixteen", "/sex-ton/"),
            ("Sjutton", "Seventeen", "/shut-ton/"),
            ("Arton",  "Eighteen", "/ar-ton/"),
            ("Nitton", "Nineteen", "/neet-ton/"),
            ("Tjugo",  "Twenty",  "/shoo-oh/"),
        ]
        let food: [(String, String, String)] = [
            ("Fika",       "Coffee break", "/fee-kah/"),
            ("Kaffe",      "Coffee",       "/kaf-eh/"),
            ("Te",         "Tea",          "/teh/"),
            ("Vatten",     "Water",        "/vat-en/"),
            ("Bröd",       "Bread",        "/brurd/"),
            ("Smör",       "Butter",       "/smur/"),
            ("Ost",        "Cheese",       "/oost/"),
            ("Köttbullar", "Meatballs",    "/shut-bul-ar/"),
            ("Lax",        "Salmon",       "/lax/"),
            ("Meny",       "Menu",         "/men-ew/"),
            ("Notan",      "The bill",     "/noo-tan/"),
            ("Äta",        "To eat",       "/eh-tah/"),
        ]
        let travel: [(String, String, String)] = [
            ("Flygplats",  "Airport",        "/flyg-plats/"),
            ("Tåg",        "Train",          "/tohg/"),
            ("Buss",       "Bus",            "/boos/"),
            ("Hotell",     "Hotel",          "/hoh-tel/"),
            ("Karta",      "Map",            "/kar-tah/"),
            ("Vänster",    "Left",           "/ven-ster/"),
            ("Höger",      "Right",          "/huh-ger/"),
            ("Rakt fram",  "Straight ahead", "/rakt fram/"),
            ("Biljett",    "Ticket",         "/bil-yet/"),
            ("Hjälp",      "Help",           "/yelp/"),
        ]
        let family: [(String, String, String)] = [
            ("Mamma",  "Mum",     "/mam-ah/"),
            ("Pappa",  "Dad",     "/pap-ah/"),
            ("Syster", "Sister",  "/sees-ter/"),
            ("Bror",   "Brother", "/broor/"),
            ("Farmor", "Grandma", "/far-moor/"),
            ("Farfar", "Grandpa", "/far-far/"),
            ("Barn",   "Child",   "/barn/"),
            ("Vän",    "Friend",  "/ven/"),
            ("Man",    "Husband", "/man/"),
            ("Fru",    "Wife",    "/froo/"),
        ]
        let freetime: [(String, String, String)] = [
            ("Fritid",    "Free time",        "/free-teed/"),
            ("Hobby",     "Hobby",            "/hob-ee/"),
            ("Vila",      "To rest",          "/vee-lah/"),
            ("Promenera", "To go for a walk", "/proh-men-eh-rah/"),
            ("Läsa",      "To read",          "/leh-sah/"),
            ("Titta",     "To watch",         "/tit-ah/"),
            ("Film",      "Film / Movie",     "/film/"),
            ("Spel",      "Game",             "/spel/"),
            ("Spela",     "To play",          "/speh-lah/"),
            ("Laga mat",  "To cook",          "/lah-gah mat/"),
        ]
        let freetime_hobbies: [(String, String, String)] = [
            ("Trädgård",   "Garden",        "/treh-gord/"),
            ("Måla",       "To paint",      "/moh-lah/"),
            ("Sy",         "To sew",        "/see/"),
            ("Sticka",     "To knit",       "/stik-ah/"),
            ("Fotografera","To photograph", "/foh-toh-gra-feh-rah/"),
            ("Virka",      "To crochet",    "/veer-kah/"),
            ("Resa",       "To travel",     "/reh-sah/"),
            ("Dansa",      "To dance",      "/dan-sah/"),
        ]
        let freetime_sports: [(String, String, String)] = [
            ("Fotboll",  "Football",  "/foot-bol/"),
            ("Simma",    "To swim",   "/sim-ah/"),
            ("Springa",  "To run",    "/spring-ah/"),
            ("Cykla",    "To cycle",  "/seek-lah/"),
            ("Skidor",   "Skis",      "/shee-dor/"),
            ("Tennis",   "Tennis",    "/ten-iss/"),
            ("Gym",      "Gym",       "/yim/"),
            ("Träna",    "To train",  "/treh-nah/"),
        ]
        let freetime_music: [(String, String, String)] = [
            ("Musik",   "Music",       "/moo-seek/"),
            ("Sjunga",  "To sing",     "/shung-ah/"),
            ("Gitarr",  "Guitar",      "/yee-tar/"),
            ("Piano",   "Piano",       "/pee-ah-no/"),
            ("Konst",   "Art",         "/konst/"),
            ("Teater",  "Theatre",     "/teh-ah-ter/"),
            ("Konsert", "Concert",     "/kon-sert/"),
            ("Melodin", "The melody",  "/meh-loh-deen/"),
        ]

        func make(_ pairs: [(String, String, String)], id: String) -> [SwedishWord] {
            pairs.map { SwedishWord(text: $0.0, translation: $0.1, phoneticGuide: $0.2, audioFileName: "", lessonID: id) }
        }
        return make(greetings,        id: "greetings")
             + make(numbers,          id: "numbers")
             + make(food,             id: "food")
             + make(travel,           id: "travel")
             + make(family,           id: "family")
             + make(freetime,         id: "freetime")
             + make(freetime_hobbies, id: "freetime_hobbies")
             + make(freetime_sports,  id: "freetime_sports")
             + make(freetime_music,   id: "freetime_music")
    }

    static let freeTimeVerbs: [VerbConjugation] = [
        VerbConjugation(infinitive: "spela",   present: "spelar",   past: "spelade",  supine: "spelat",   english: "play"),
        VerbConjugation(infinitive: "läsa",    present: "läser",    past: "läste",    supine: "läst",     english: "read"),
        VerbConjugation(infinitive: "springa", present: "springer", past: "sprang",   supine: "sprungit", english: "run"),
        VerbConjugation(infinitive: "sjunga",  present: "sjunger",  past: "sjöng",    supine: "sjungit",  english: "sing"),
        VerbConjugation(infinitive: "simma",   present: "simmar",   past: "simmade",  supine: "simmat",   english: "swim"),
        VerbConjugation(infinitive: "titta",   present: "tittar",   past: "tittade",  supine: "tittat",   english: "watch"),
        VerbConjugation(infinitive: "dansa",   present: "dansar",   past: "dansade",  supine: "dansat",   english: "dance"),
        VerbConjugation(infinitive: "måla",    present: "målar",    past: "målade",   supine: "målat",    english: "paint"),
    ]
}

// MARK: - VIEW MODEL
@Observable
class LessonViewModel {
    var currentQuestionIndex = 0
    var score = 0
    var isFinished = false
    var showingFeedback = false
    var wasCorrect = false
    var sessionWords: [SwedishWord] = []
    var options: [String] = []
    var allWords: [SwedishWord] = []

    init(words: [SwedishWord], allWords: [SwedishWord]) {
        self.sessionWords = words.shuffled()
        self.allWords = allWords
        prepareQuestion()
    }

    func prepareQuestion() {
        guard currentQuestionIndex < sessionWords.count else { isFinished = true; return }
        let correct = sessionWords[currentQuestionIndex].translation
        let distractors = allWords.filter { $0.translation != correct }.shuffled().prefix(3).map { $0.translation }
        options = ([correct] + distractors).shuffled()
    }

    func checkAnswer(_ selected: String) {
        wasCorrect = selected == sessionWords[currentQuestionIndex].translation
        if wasCorrect { score += 1 }
        UINotificationFeedbackGenerator().notificationOccurred(wasCorrect ? .success : .error)
        showingFeedback = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            self.showingFeedback = false
            self.currentQuestionIndex += 1
            self.prepareQuestion()
        }
    }
}

// MARK: - MAIN TAB COORDINATOR
struct MainTabView: View {
    @State private var selectedTab = 2
    @State private var tutor = SwedishTutorModel()
    @State private var isTutorComposerFocused = false
    @State private var isDictionarySearchFocused = false

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Dictionary", systemImage: "character.book.closed.fill", value: 0) {
                DictionaryView(isSearchFocused: $isDictionarySearchFocused) { headword in
                    tutor.explainDictionaryEntry(headword)
                    selectedTab = 3
                }
            }
            Tab("Learn", systemImage: "book.fill", value: 1) {
                LearnPathView { tip in
                    tutor.explainGrammarTip(tip)
                    selectedTab = 3
                }
            }
            Tab("Home", systemImage: "house.fill", value: 2) {
                HomeView()
            }
            Tab("Agneta", systemImage: "person.fill", value: 3) {
                SwedishTutorView(isComposerFocused: $isTutorComposerFocused, tutor: tutor)
            }
            Tab("Collect", systemImage: "leaf.fill", value: 4) {
                CollectiblesView()
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(CozyTheme.forestMoss)
        .toolbarBackground(.hidden, for: .tabBar)
        .toolbar(isTutorComposerFocused ? .hidden : .visible, for: .tabBar)
        .onChange(of: selectedTab) { _, _ in
            isTutorComposerFocused = false
            isDictionarySearchFocused = false
        }
        .fontDesign(.rounded)
    }
}

// MARK: - DASHBOARD VIEW
struct DashboardView: View {
    @Query private var allWords: [SwedishWord]
    @Query private var allStats: [UserStats]
    @Environment(\.modelContext) private var modelContext

    private var stats: UserStats? { allStats.first }
    private var completedIDs: Set<String> { Set(stats?.completedLessonIDs ?? []) }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.clear
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(spacing: 14) {
                            ForEach(LessonCatalogue.all) { lesson in
                                let lessonWords = allWords.filter { $0.lessonID == lesson.id }
                                let isCompleted = completedIDs.contains(lesson.id)
                                NavigationLink(destination: LessonView(
                                    viewModel: LessonViewModel(words: lessonWords, allWords: allWords),
                                    lessonTitle: lesson.title,
                                    lessonID: lesson.id,
                                    onComplete: { recordLessonCompleted(lessonID: lesson.id) }
                                )) {
                                    LessonRow(lesson: lesson, wordCount: lessonWords.count, isCompleted: isCompleted)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 115)
                }
            }
            .navigationTitle("")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    CozyNavigationTitle(title: "Hej! 👋")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        if allWords.isEmpty {
                            Button(action: seedData) {
                                Label("Load Lessons", systemImage: "arrow.down.circle")
                            }
                            .buttonStyle(.bordered)
                        } else {
                            StreakBadge(streak: stats?.currentStreak ?? 0)
                        }
                        ProfileNavigationButton()
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    private func recordLessonCompleted(lessonID: String) {
        if let s = stats { s.recordLessonCompleted(lessonID: lessonID) }
        else { let s = UserStats(); modelContext.insert(s); s.recordLessonCompleted(lessonID: lessonID) }
    }

    private func seedData() {
        guard allWords.isEmpty else { return }
        SwedishWord.seedAll().forEach { modelContext.insert($0) }
        if allStats.isEmpty { modelContext.insert(UserStats()) }
    }
}

// MARK: - STREAK BADGE
struct StreakBadge: View {
    let streak: Int
    @State private var pulsing = false

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: streak > 0 ? "flame.fill" : "flame")
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(streak > 0 ? CozyTheme.warmTerracotta : CozyTheme.mutedCocoa)
                .scaleEffect(pulsing ? 1.15 : 1.0)
                .animation(
                    streak > 0 ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true) : .default,
                    value: pulsing
                )
            Text("\(streak)")
                .font(.subheadline.bold())
                .foregroundStyle(streak > 0 ? CozyTheme.warmTerracotta : CozyTheme.mutedCocoa)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .background(CozyTheme.linenCream, in: Capsule())
        
        .shadow(color: CozyTheme.espressoBrown.opacity(0.06), radius: 6, x: 0, y: 2)
        .onAppear { pulsing = streak > 0 }
        .onChange(of: streak) { _, new in withAnimation { pulsing = new > 0 } }
    }
}

// MARK: - LESSON ROW
struct LessonRow: View {
    let lesson: LessonCatalogue
    let wordCount: Int
    var isCompleted: Bool = false

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(lesson.accentColor.opacity(0.18))
                    .frame(width: 48, height: 48)
                Image(systemName: lesson.iconName)
                    .font(.system(size: 20, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(lesson.accentColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(lesson.title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(CozyTheme.espressoBrown)
                Text(lesson.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
                Text("\(wordCount) words")
                    .font(.caption2.bold())
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(CozyTheme.linenCream)
                    .clipShape(Capsule())
                    .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline))
                    .padding(.top, 2)
            }

            Spacer()

            if isCompleted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(CozyTheme.forestMoss)
            } else {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(CozyTheme.mutedCocoa.opacity(0.7))
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 22))
        
        .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

// MARK: - LEARN TAB
struct LessonCatalogueView: View {
    @Query private var allWords: [SwedishWord]
    @Query private var allStats: [UserStats]
    @State private var showingFlashcards = false
    @State private var showingTips = false

    private var stats: UserStats? { allStats.first }
    private var completedIDs: Set<String> { Set(stats?.completedLessonIDs ?? []) }
    private var bookmarkedWords: [SwedishWord] { allWords.filter { $0.isBookmarked } }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.clear
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {

                        // Bookmarked Flashcards banner
                        if !bookmarkedWords.isEmpty {
                            Button { showingFlashcards = true } label: {
                                HStack(spacing: 14) {
                                    ZStack {
                                        Circle().fill(CozyTheme.honeyAmber.opacity(0.22)).frame(width: 44, height: 44)
                                        Image(systemName: "bookmark.fill")
                                            .font(.system(size: 18, weight: .semibold))
                                            .foregroundStyle(CozyTheme.honeyAmber)
                                    }
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("Bookmarked Flashcards")
                                            .font(.headline.weight(.semibold))
                                            .foregroundStyle(CozyTheme.espressoBrown)
                                        Text("\(bookmarkedWords.count) saved word\(bookmarkedWords.count == 1 ? "" : "s")")
                                            .font(.subheadline)
                                            .foregroundStyle(CozyTheme.mutedCocoa)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(CozyTheme.mutedCocoa.opacity(0.7))
                                }
                                .padding(.vertical, 14).padding(.horizontal, 16)
                                .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 22))
                                
                                .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 10, x: 0, y: 4)
                            }
                            .buttonStyle(.plain)
                        }

                        // Grammar Tips banner
                        Button { showingTips = true } label: {
                            HStack(spacing: 14) {
                                ZStack {
                                    Circle().fill(CozyTheme.warmTerracotta.opacity(0.18)).frame(width: 44, height: 44)
                                    Image(systemName: "lightbulb.fill")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(CozyTheme.warmTerracotta)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Grammar Tips & Rules")
                                        .font(.headline.weight(.semibold))
                                        .foregroundStyle(CozyTheme.espressoBrown)
                                    Text("\(GrammarTip.all.count) tips for Swedish")
                                        .font(.subheadline)
                                        .foregroundStyle(CozyTheme.mutedCocoa)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(CozyTheme.mutedCocoa.opacity(0.7))
                            }
                            .padding(.vertical, 14).padding(.horizontal, 16)
                            .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 22))
                            
                            .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 10, x: 0, y: 4)
                        }
                        .buttonStyle(.plain)

                        Text("Välj en lektion")
                            .font(.caption.bold())
                            .foregroundStyle(CozyTheme.warmTerracotta)
                            .textCase(.uppercase)
                            .tracking(1.2)
                            .padding(.top, 4)

                        VStack(spacing: 14) {
                            ForEach(LessonCatalogue.all) { lesson in
                                let lessonWords = allWords.filter { $0.lessonID == lesson.id }
                                let isCompleted = completedIDs.contains(lesson.id)
                                if lesson.subcategoryIDs.isEmpty {
                                    NavigationLink(destination: LessonView(
                                        viewModel: LessonViewModel(words: lessonWords, allWords: allWords),
                                        lessonTitle: lesson.title,
                                        lessonID: lesson.id,
                                        onComplete: {}
                                    )) {
                                        LessonRow(lesson: lesson, wordCount: lessonWords.count, isCompleted: isCompleted)
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    NavigationLink(destination: LessonDetailView(
                                        lesson: lesson,
                                        allWords: allWords
                                    )) {
                                        LessonRow(lesson: lesson, wordCount: lessonWords.count, isCompleted: isCompleted)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 115)
                }
            }
            .navigationTitle("Learn")
            .sheet(isPresented: $showingFlashcards) { BookmarkedFlashcardsView(words: bookmarkedWords) }
            .sheet(isPresented: $showingTips) { GrammarTipsView() }
        }
        .scrollContentBackground(.hidden)
    }
}

// MARK: - LESSON DETAIL VIEW
struct LessonDetailView: View {
    let lesson: LessonCatalogue
    let allWords: [SwedishWord]
    @Query private var allStats: [UserStats]

    private var stats: UserStats? { allStats.first }
    private var completedIDs: Set<String> { Set(stats?.completedLessonIDs ?? []) }
    private var coreWords: [SwedishWord] { allWords.filter { $0.lessonID == lesson.id } }
    private var subcategories: [LessonCatalogue] {
        LessonCatalogue.subcategories.filter { lesson.subcategoryIDs.contains($0.id) }
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "Core Vocabulary")
                        NavigationLink(destination: LessonView(
                            viewModel: LessonViewModel(words: coreWords, allWords: allWords),
                            lessonTitle: lesson.title,
                            lessonID: lesson.id,
                            onComplete: {}
                        )) {
                            LessonRow(lesson: lesson, wordCount: coreWords.count, isCompleted: completedIDs.contains(lesson.id))
                        }
                        .buttonStyle(.plain)
                    }

                    if !subcategories.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel(text: "Topics")
                            VStack(spacing: 14) {
                                ForEach(subcategories) { sub in
                                    let subWords = allWords.filter { $0.lessonID == sub.id }
                                    NavigationLink(destination: LessonView(
                                        viewModel: LessonViewModel(words: subWords, allWords: allWords),
                                        lessonTitle: sub.title,
                                        lessonID: sub.id,
                                        onComplete: {}
                                    )) {
                                        LessonRow(lesson: sub, wordCount: subWords.count, isCompleted: completedIDs.contains(sub.id))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if lesson.id == "freetime" {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel(text: "Verb Forms")
                            VerbConjugationTable(verbs: SwedishWord.freeTimeVerbs)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 115)
            }
        }
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.large)
        .scrollContentBackground(.hidden)
    }
}

// MARK: - VERB CONJUGATION TABLE
struct VerbConjugationTable: View {
    let verbs: [VerbConjugation]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                HeaderCell(text: "Infinitive")
                HeaderCell(text: "Present")
                HeaderCell(text: "Past")
                HeaderCell(text: "Supine")
            }
            .background(CozyTheme.linenCream)

            ForEach(verbs, id: \.infinitive) { verb in
                HStack(spacing: 0) {
                    // Tap the infinitive cell to hear pronunciation
                    Button { SwedishSpeechService.shared.speak("att " + verb.infinitive) } label: {
                        DataCell(text: "att " + verb.infinitive, isBold: true)
                    }
                    .buttonStyle(.plain)
                    DataCell(text: verb.present)
                    DataCell(text: verb.past)
                    DataCell(text: verb.supine)
                }
                .background(CozyTheme.linenCream)
                Divider().background(CozyTheme.toastedAlmond)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(CozyTheme.surfaceOutline))
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 16))
        
        .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 8, x: 0, y: 3)
    }
}

private struct HeaderCell: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption2.bold())
            .foregroundStyle(CozyTheme.espressoBrown)
            .textCase(.uppercase)
            .tracking(0.6)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
    }
}

private struct DataCell: View {
    let text: String
    var isBold: Bool = false
    var body: some View {
        Text(text)
            .font(isBold ? .caption.weight(.semibold) : .caption)
            .foregroundStyle(isBold ? CozyTheme.espressoBrown : CozyTheme.mutedCocoa)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .padding(.horizontal, 4)
    }
}

// MARK: - SECTION LABEL
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption.bold())
            .foregroundStyle(CozyTheme.warmTerracotta)
            .textCase(.uppercase)
            .tracking(1.2)
    }
}

// MARK: - GRAMMAR TIPS VIEW
struct GrammarTipsView: View {
    @Environment(\.dismiss) private var dismiss
    let onAskAgneta: ((GrammarTip) -> Void)?

    init(onAskAgneta: ((GrammarTip) -> Void)? = nil) {
        self.onAskAgneta = onAskAgneta
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ScrollView {
                    VStack(spacing: 16) {
                        ForEach(GrammarTip.all) { tip in
                            NavigationLink {
                                if let _ = onAskAgneta {
                                    GrammarTipDetailView(tip: tip) {
                                        requestAgneta(for: tip)
                                    }
                                } else {
                                    GrammarTipDetailView(tip: tip)
                                }
                            } label: {
                                GrammarTipCard(tip: tip)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 40)
                }
            }
            .navigationTitle("Grammar Tips")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(CozyTheme.forestMoss)
                }
            }
            .scrollContentBackground(.hidden)
        }
    }

    private func requestAgneta(for tip: GrammarTip) {
        guard let onAskAgneta else { return }
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            onAskAgneta(tip)
        }
    }
}

struct GrammarTipCard: View {
    let tip: GrammarTip

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(tip.accentColor.opacity(0.18)).frame(width: 40, height: 40)
                    Image(systemName: tip.iconName)
                        .font(.system(size: 17, weight: .semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(tip.accentColor)
                }
                Text(tip.title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(CozyTheme.espressoBrown)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
            Text(tip.rule)
                .font(.subheadline)
                .foregroundStyle(CozyTheme.warmCharcoal)
                .fixedSize(horizontal: false, vertical: true)
            Text(tip.example)
                .font(.subheadline.italic())
                .foregroundStyle(CozyTheme.forestMoss)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CozyTheme.forestMoss.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text("Tap to explore")
                .font(.caption.weight(.medium))
                .foregroundStyle(CozyTheme.mutedCocoa)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(16)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 20))
        
        .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 8, x: 0, y: 3)
        .contentShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens a detailed explanation and examples")
    }
}

private struct GrammarTipDetailView: View {
    let tip: GrammarTip
    let onAskAgneta: (() -> Void)?

    init(tip: GrammarTip, onAskAgneta: (() -> Void)? = nil) {
        self.tip = tip
        self.onAskAgneta = onAskAgneta
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("GRAMMAR GUIDE", systemImage: tip.iconName)
                            .font(.caption.bold())
                            .tracking(1)
                            .foregroundStyle(tip.accentColor)
                        Text(tip.title)
                            .font(.system(size: 30, weight: .bold, design: .rounded))
                            .foregroundStyle(CozyTheme.espressoBrown)
                        Text(tip.rule)
                            .font(.headline)
                            .foregroundStyle(CozyTheme.warmCharcoal)
                        Text(tip.explanation)
                            .font(.body)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 22))
                    

                    VStack(alignment: .leading, spacing: 12) {
                        Text("EXAMPLES")
                            .font(.caption.bold())
                            .tracking(1.1)
                            .foregroundStyle(CozyTheme.warmTerracotta)
                        ForEach(Array(tip.detailedExamples.enumerated()), id: \.offset) { _, example in
                            HStack(alignment: .top, spacing: 10) {
                                Image(systemName: "sparkle")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(tip.accentColor)
                                    .padding(.top, 3)
                                Text(example)
                                    .font(.body)
                                    .foregroundStyle(CozyTheme.warmCharcoal)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: 0)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(CozyTheme.linenCream.opacity(0.85), in: RoundedRectangle(cornerRadius: 15))
                        }
                    }

                    if let onAskAgneta {
                        Button(action: onAskAgneta) {
                            Label("Ask Agneta to explain this grammar", systemImage: "sparkles")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CozyTheme.forestMoss)
                        .accessibilityHint("Start a new Agneta conversation about this grammar guide")
                    }

                    Text("Tip: read the Swedish example aloud, then notice the word order or ending shown in the rule.")
                        .font(.subheadline.italic())
                        .foregroundStyle(CozyTheme.forestMoss)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(CozyTheme.forestMoss.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
                }
                .padding(18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(tip.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - BOOKMARKED FLASHCARDS VIEW
struct BookmarkedFlashcardsView: View {
    let words: [SwedishWord]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @AppStorage("flashcards.showPictures") private var showFlashcardPictures = true
    @State private var showingAddFlashcard = false
    @State private var studyWords: [SwedishWord]
    @State private var currentIndex = 0
    @State private var isShowingTranslation = false
    @AppStorage("flashcards.imageOnlyMode") private var isShowingPicturePreview = false
    @Namespace private var artworkTransition
    @State private var offset: CGFloat = 0
    @State private var isAnimatingCardTransition = false
    @State private var isDone = false
    @State private var showingClearConfirmation = false

    init(words: [SwedishWord]) {
        self.words = words
        _studyWords = State(initialValue: words)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                if studyWords.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "bookmark.slash")
                            .font(.system(size: 48, weight: .semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                        Text("No flashcards saved").font(.title3.bold()).foregroundStyle(CozyTheme.espressoBrown)
                        Text("Add your own Swedish word and translation, or save a word from a lesson or dictionary.")
                            .font(.subheadline).foregroundStyle(CozyTheme.mutedCocoa)
                            .multilineTextAlignment(.center).padding(.horizontal, 32)
                    }
                } else if isDone {
                    VStack(spacing: 22) {
                        Spacer()
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 56, weight: .semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(CozyTheme.forestMoss)
                        Text("All done!").font(.system(size: 28, weight: .bold, design: .rounded)).foregroundStyle(CozyTheme.espressoBrown)
                        Text("You reviewed all \(studyWords.count) bookmarked word\(studyWords.count == 1 ? "" : "s").")
                            .font(.subheadline).foregroundStyle(CozyTheme.mutedCocoa)
                        Spacer()
                        Button("Start Over") {
                            withAnimation {
                                currentIndex = 0
                                isShowingTranslation = false
                                isDone = false
                            }
                        }
                        .buttonStyle(.bordered)
                        .padding(.bottom, 32)
                    }
                } else {
                    VStack(spacing: 24) {
                        HStack {
                            Text("\(currentIndex + 1) / \(studyWords.count)")
                                .font(.subheadline.bold())
                                .foregroundStyle(CozyTheme.espressoBrown)
                                .padding(.horizontal, 14).padding(.vertical, 7)
                                .background(CozyTheme.linenCream, in: Capsule())
                                
                            Spacer()
                            SpeakButton(text: studyWords[currentIndex].text)
                            Button {
                                withAnimation(.spring(response: 0.62, dampingFraction: 0.86)) {
                                    showFlashcardPictures = true
                                    isShowingPicturePreview.toggle()
                                    isShowingTranslation = false
                                }
                            } label: {
                                Image(systemName: isShowingPicturePreview ? "eye.slash" : "eye")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(CozyTheme.forestMoss)
                                    .frame(width: 42, height: 42)
                                    .background(CozyTheme.linenCream, in: Circle())
                                    .contentTransition(.symbolEffect(.replace))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(isShowingPicturePreview ? "Exit picture preview" : "Preview picture")
                            .accessibilityHint(
                                isShowingPicturePreview
                                    ? "Return to the word and answer card"
                                    : "Show only the picture on the flashcard"
                            )
                        }
                        .padding(.horizontal, 18)

                        ProgressView(value: Double(currentIndex), total: Double(studyWords.count))
                            .tint(CozyTheme.honeyAmber)
                            .padding(.horizontal, 18)

                        Spacer(minLength: 4)

                        Group {
                            if isShowingPicturePreview {
                                Button {
                                    withAnimation(.spring(response: 0.62, dampingFraction: 0.86)) {
                                        isShowingTranslation = true
                                    }
                                } label: {
                                    FlashcardArtworkView(
                                        word: studyWords[currentIndex],
                                        height: 360,
                                        showsSourceLink: false
                                    )
                                    .matchedGeometryEffect(
                                        id: studyWords[currentIndex].id,
                                        in: artworkTransition
                                    )
                                    .overlay(alignment: .bottom) {
                                        Group {
                                            if isShowingTranslation {
                                                Text(studyWords[currentIndex].translation)
                                                    .font(.title2.bold())
                                                    .foregroundStyle(CozyTheme.espressoBrown)
                                                    .frame(maxWidth: .infinity)
                                                    .padding(.vertical, 20)
                                                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
                                                    .padding(14)
                                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                                            } else {
                                                Text("Tap to reveal answer")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(.white)
                                                    .padding(.horizontal, 13)
                                                    .padding(.vertical, 8)
                                                    .background(.black.opacity(0.42), in: Capsule())
                                                    .padding(14)
                                            }
                                        }
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 360)
                                    .clipShape(RoundedRectangle(cornerRadius: 28))
                                    .contentShape(RoundedRectangle(cornerRadius: 28))
                                }
                                .buttonStyle(.plain)
                                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                                .accessibilityLabel("Picture preview. Tap to reveal answer")
                            } else {
                                Button {
                                    withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) {
                                        isShowingTranslation.toggle()
                                    }
                                } label: {
                                    VStack(spacing: 0) {
                                        if showFlashcardPictures {
                                            FlashcardArtworkView(
                                                word: studyWords[currentIndex],
                                                height: 136
                                            )
                                            .matchedGeometryEffect(
                                                id: studyWords[currentIndex].id,
                                                in: artworkTransition
                                            )
                                            .transition(.opacity.combined(with: .move(edge: .top)))
                                        }

                                        VStack(spacing: 10) {
                                            Text(isShowingTranslation ? "Answer" : "Tap to reveal translation")
                                                .font(.caption.bold())
                                                .foregroundStyle(CozyTheme.warmTerracotta)
                                                .textCase(.uppercase)
                                                .tracking(1.4)
                                            Text(studyWords[currentIndex].text)
                                                .font(.system(size: 42, weight: .bold, design: .rounded))
                                                .foregroundStyle(CozyTheme.espressoBrown)
                                            if !studyWords[currentIndex].phoneticGuide.isEmpty {
                                                Text(studyWords[currentIndex].phoneticGuide)
                                                    .font(.subheadline.italic())
                                                    .foregroundStyle(CozyTheme.mutedCocoa)
                                            }
                                            if isShowingTranslation {
                                                Divider().padding(.horizontal, 20)
                                                Text(studyWords[currentIndex].translation)
                                                    .font(.title2.bold())
                                                    .foregroundStyle(CozyTheme.forestMoss)
                                                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
                                            }
                                        }
                                        .padding(.vertical, 22)
                                        .padding(.horizontal, 24)
                                        .frame(maxWidth: .infinity)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 360)
                                    .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 28))
                                    .clipShape(RoundedRectangle(cornerRadius: 28))
                                    .contentShape(RoundedRectangle(cornerRadius: 28))
                                }
                                .buttonStyle(.plain)
                                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                                .accessibilityHint("Tap to reveal the translation")
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 28))
                        .clipShape(RoundedRectangle(cornerRadius: 28))
                        .shadow(color: CozyTheme.espressoBrown.opacity(0.08), radius: 14, x: 0, y: 6)
                        .padding(.horizontal, 18)
                        .accessibilityHint("Swipe left for the next card or right for the previous card")
                        .simultaneousGesture(
                            DragGesture(minimumDistance: 28)
                                .onEnded { value in
                                    let horizontal = value.translation.width
                                    guard abs(horizontal) > 90, abs(horizontal) > abs(value.translation.height) * 1.2 else {
                                        return
                                    }
                                    if horizontal < 0 {
                                        if currentIndex < studyWords.count - 1 {
                                            swipeCard(direction: 1)
                                        } else {
                                            withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
                                                isDone = true
                                            }
                                        }
                                    } else if horizontal > 0, currentIndex > 0 {
                                        swipeCard(direction: -1)
                                    }
                                }
                        )
                        .offset(x: offset)
                        .onChange(of: currentIndex) { _, _ in
                            isShowingTranslation = false
                            if studyWords.indices.contains(currentIndex) {
                                SwedishSpeechService.shared.speak(studyWords[currentIndex].text)
                            }
                        }

                        Spacer()

                        HStack(spacing: 20) {
                            Button {
                                guard currentIndex > 0 else { return }
                                swipeCard(direction: -1)
                            } label: {
                                Label("Previous", systemImage: "arrow.left").font(.headline).foregroundStyle(CozyTheme.espressoBrown)
                            }
                            .buttonStyle(.bordered)
                            .disabled(currentIndex == 0 || isAnimatingCardTransition)

                            Spacer()

                            Button {
                                if currentIndex < studyWords.count - 1 { swipeCard(direction: 1) }
                                else { withAnimation { isDone = true } }
                            } label: {
                                Label(currentIndex < studyWords.count - 1 ? "Next" : "Finish",
                                      systemImage: currentIndex < studyWords.count - 1 ? "arrow.right" : "checkmark")
                                    .font(.headline).foregroundStyle(.white)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(CozyTheme.forestMoss)
                            .disabled(isAnimatingCardTransition)
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 32)
                    }
                }
            }
            .navigationTitle("Flashcards")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Toggle(isOn: $showFlashcardPictures) {
                            Label("Enable picture previews", systemImage: "photo")
                        }
                        if !studyWords.isEmpty {
                            Divider()
                            Button(role: .destructive, action: removeCurrentCard) {
                                Label("Remove This Card", systemImage: "bookmark.slash")
                            }
                            Button(role: .destructive) {
                                showingClearConfirmation = true
                            } label: {
                                Label("Clear All Flashcards", systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundStyle(CozyTheme.forestMoss)
                    }
                    .accessibilityLabel("Flashcard settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 16) {
                        Button {
                            showingAddFlashcard = true
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                                .foregroundStyle(CozyTheme.forestMoss)
                        }
                        .accessibilityLabel("Add custom flashcard")
                        Button("Done") { dismiss() }.foregroundStyle(CozyTheme.forestMoss)
                    }
                }
            }
            .sheet(isPresented: $showingAddFlashcard) {
                CustomFlashcardForm { newWord in
                    studyWords.append(newWord)
                    currentIndex = studyWords.count - 1
                    isShowingTranslation = false
                    isDone = false
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .confirmationDialog(
                "Clear all flashcards?",
                isPresented: $showingClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("Clear All Flashcards", role: .destructive, action: clearAllFlashcards)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes your saved cards. Your dictionary and lesson words will stay.")
            }
            .scrollContentBackground(.hidden)
            .onChange(of: showFlashcardPictures) { _, enabled in
                if !enabled { isShowingPicturePreview = false }
            }
        }
        .onAppear {
            if !studyWords.isEmpty { SwedishSpeechService.shared.speak(studyWords[0].text) }
        }
    }

    private func removeCurrentCard() {
        guard studyWords.indices.contains(currentIndex) else { return }
        let removedWord = studyWords.remove(at: currentIndex)
        removedWord.isBookmarked = false
        FlashcardArtworkStore.deleteArtwork(for: removedWord)
        if currentIndex >= studyWords.count {
            currentIndex = max(0, studyWords.count - 1)
        }
        isShowingTranslation = false
        isDone = false
        try? modelContext.save()
    }

    private func clearAllFlashcards() {
        for word in studyWords {
            word.isBookmarked = false
            FlashcardArtworkStore.deleteArtwork(for: word)
        }
        studyWords.removeAll()
        currentIndex = 0
        isShowingTranslation = false
        isDone = false
        try? modelContext.save()
    }

    private func swipeCard(direction: CGFloat) {
        guard !isAnimatingCardTransition else { return }
        let nextIndex = currentIndex + (direction > 0 ? 1 : -1)
        guard studyWords.indices.contains(nextIndex) else { return }
        isAnimatingCardTransition = true
        withAnimation(.easeInOut(duration: 0.2)) { offset = direction * 300 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            currentIndex = nextIndex
            isShowingTranslation = false
            isShowingPicturePreview = false
            offset = -direction * 300
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                offset = 0
                isAnimatingCardTransition = false
            }
        }
    }
}

// MARK: - COLLECT & DECORATE
private struct LegacyRoomStickerPlacement: Decodable {
    let id: UUID
    let roomID: String
    let stickerID: String
    let x: Double
    let y: Double
}

struct CollectiblesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var allStats: [UserStats]
    @Query private var storedPlacements: [RoomStickerPlacement]
    @AppStorage("tama.room-sticker-placements.v1") private var legacyEncodedPlacements = ""
    @State private var selectedRoom: DecorRoom?
    @State private var shelfExpanded = false
    @State private var didMigratePlacements = false

    private var stickerIDs: [String] {
        let stats = allStats.first
        let storedIDs = CollectedSticker.orderedIDs(from: stats?.unlockedFurniture ?? [])
        let earnedCount = max(storedIDs.count, stats?.completedLessonIDs.count ?? 0)
        return (0..<earnedCount).map { "sticker-\($0 + 1)" }
    }

    private var placements: [RoomStickerPlacement] {
        storedPlacements
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Make yourself at home")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(CozyTheme.espressoBrown)
                            Text("Finish lessons to collect stickers, then make each room your own.")
                                .font(.subheadline)
                                .foregroundStyle(CozyTheme.mutedCocoa)
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 18)

                        ForEach(DecorRoom.all) { room in
                            Button {
                                selectedRoom = room
                            } label: {
                                HStack(spacing: 14) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 18)
                                            .fill(room.accent.opacity(0.14))
                                            .frame(width: 62, height: 62)
                                        Image(systemName: room.symbol)
                                            .font(.system(size: 25, weight: .medium))
                                            .symbolRenderingMode(.hierarchical)
                                            .foregroundStyle(room.accent)
                                    }
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(room.title)
                                            .font(.headline.weight(.semibold))
                                            .foregroundStyle(CozyTheme.espressoBrown)
                                        Text(room.subtitle)
                                            .font(.subheadline)
                                            .foregroundStyle(CozyTheme.mutedCocoa)
                                        Text("\(decorationCount(for: room)) decorations")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(room.accent)
                                    }
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right")
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(CozyTheme.mutedCocoa)
                                }
                                .padding(14)
                                .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 22))
                                .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(CozyTheme.surfaceOutline))
                                .shadow(color: CozyTheme.espressoBrown.opacity(0.045), radius: 8, x: 0, y: 4)
                                .contentShape(RoundedRectangle(cornerRadius: 22))
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 18)
                        }
                    }
                    .padding(.bottom, 18)
                }
                .scrollIndicators(.hidden)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                HeaderView(title: "Collect") {
                    ProfileNavigationButton()
                }
            }
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                StickerShelf(stickerIDs: stickerIDs, isExpanded: $shelfExpanded)
                    .padding(.bottom, 16)
            }
            .fullScreenCover(item: $selectedRoom) { room in
                DecoratedRoomView(room: room, stickerIDs: stickerIDs)
            }
            .task { migrateLegacyPlacements() }
        }
        .containerBackground(.clear, for: .navigation)
        .background(.clear)
    }

    private func migrateLegacyPlacements() {
        guard !didMigratePlacements else { return }
        didMigratePlacements = true
        guard storedPlacements.isEmpty,
              let data = legacyEncodedPlacements.data(using: .utf8),
              let legacy = try? JSONDecoder().decode([LegacyRoomStickerPlacement].self, from: data) else { return }
        for placement in legacy {
            modelContext.insert(
                RoomStickerPlacement(
                    id: placement.id,
                    roomID: placement.roomID,
                    stickerID: placement.stickerID,
                    x: placement.x,
                    y: placement.y
                )
            )
        }
        try? modelContext.save()
    }

    private func decorationCount(for room: DecorRoom) -> Int {
        storedPlacements.filter { placement in
            placement.roomID == room.id
        }.count
    }
}

// MARK: - LESSON VIEW
struct LessonView: View {
    init(
        viewModel _: LessonViewModel,
        lessonTitle: String,
        lessonID: String,
        onComplete: @escaping () -> Void
    ) {
        self.lessonTitle = lessonTitle
        self.lessonID = lessonID
        self.onComplete = onComplete
        _level = AppStorage(wrappedValue: 1, "lesson.level.\(lessonID)")
    }

    @State private var lesson: LessonUnit?
    @AppStorage private var level: Int
    @State private var questionIndex = 0
    @State private var correctCount = 0
    @State private var builtSentence: [String] = []
    @State private var feedback: (correct: Bool, answer: String)?
    @State private var isLoading = true
    @State private var loadingError: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var savedWords: [SwedishWord]

    let lessonTitle: String
    let lessonID: String
    let onComplete: () -> Void

    private var currentQuestion: LessonQuestion? {
        guard let lesson, lesson.questions.indices.contains(questionIndex) else { return nil }
        return lesson.questions[questionIndex]
    }

    private var isFinished: Bool {
        guard let lesson else { return false }
        return questionIndex >= lesson.questions.count
    }

    var body: some View {
        ZStack {
            AppBackground()
            Group {
                if isLoading {
                    ProgressView("Preparing your lesson…")
                        .tint(CozyTheme.forestMoss)
                } else if let loadingError {
                    ContentUnavailableView(
                        "Lesson unavailable",
                        systemImage: "book.closed",
                        description: Text(loadingError)
                    )
                } else if let lesson, isFinished {
                    completionView(for: lesson)
                } else if let lesson, let question = currentQuestion {
                    questionView(question, in: lesson)
                }
            }
            .animation(.snappy(duration: 0.25), value: questionIndex)

            if let feedback {
                VStack(spacing: 8) {
                    FeedbackBanner(isCorrect: feedback.correct)
                    if !feedback.correct {
                        Text("Answer: \(feedback.answer)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CozyTheme.espressoBrown)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(CozyTheme.linenCream, in: Capsule())
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 24)
                .zIndex(1)
            }
        }
        .navigationTitle(lessonTitle)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: level) {
            await loadLesson()
        }
        .onChange(of: questionIndex) { _, _ in
            speakListeningPromptIfNeeded()
        }
    }

    private func questionView(_ question: LessonQuestion, in lesson: LessonUnit) -> some View {
        VStack(spacing: 20) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.subheadline.bold())
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .padding(10)
                }
                .buttonStyle(.bordered)
                Spacer()
                VStack(alignment: .trailing, spacing: 3) {
                    Text(lesson.level.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CozyTheme.warmTerracotta)
                    Text("\(questionIndex + 1) of \(lesson.questions.count)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                }
            }
            .padding(.horizontal, 18)
            ProgressView(value: Double(questionIndex + 1), total: Double(lesson.questions.count))
                .tint(CozyTheme.forestMoss)
                .padding(.horizontal, 18)

            VStack(spacing: 16) {
                Label(question.type.title, systemImage: question.type.symbol)
                    .font(.caption.bold())
                    .foregroundStyle(CozyTheme.warmTerracotta)
                    .textCase(.uppercase)
                    .tracking(1.1)

                switch question.type {
                case .selection:
                    Text("Which Swedish word means…")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                    Text(question.english)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.espressoBrown)
                case .listening:
                    Text("Listen to Tama’s Swedish pronunciation")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                    Button { speak(question.swedish) } label: {
                        Label("Play word", systemImage: "speaker.wave.2.fill")
                            .font(.headline)
                            .foregroundStyle(CozyTheme.forestMoss)
                            .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                case .translation:
                    Text(question.english)
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.espressoBrown)
                    Text("Choose the Swedish translation")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                case .sentenceBuilding:
                    Text("Put these words in order")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                    Text("“\(question.english)”")
                        .font(.system(size: 27, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.espressoBrown)
                    sentenceBuilder(question)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(22)
            .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 26))
            
            .padding(.horizontal, 18)

            if question.type != .sentenceBuilding {
                VStack(spacing: 10) {
                    ForEach(question.options, id: \.self) { option in
                        Button { answer(option, for: question) } label: {
                            Text(option)
                                .font(.headline)
                                .foregroundStyle(CozyTheme.espressoBrown)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 15)
                        }
                        .buttonStyle(.bordered)
                        .disabled(feedback != nil)
                    }
                }
                .padding(.horizontal, 18)
            }

            Spacer(minLength: 0)
        }
        .padding(.top, 12)
    }

    private func sentenceBuilder(_ question: LessonQuestion) -> some View {
        VStack(spacing: 14) {
            HStack(spacing: 7) {
                ForEach(Array(builtSentence.enumerated()), id: \.offset) { _, token in
                    Text(token)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(CozyTheme.linenCream, in: Capsule())
                }
                if builtSentence.isEmpty {
                    Text("Tap words below")
                        .font(.caption)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
            }
            .frame(minHeight: 36)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 8)], spacing: 8) {
                ForEach(Array(question.sentenceTokens.enumerated()), id: \.offset) { index, token in
                    Button {
                        guard builtSentence.count <= index || !token.isEmpty else { return }
                        builtSentence.append(token)
                    } label: {
                        Text(token)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CozyTheme.espressoBrown)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 9)
                            .background(CozyTheme.linenCream, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(tokenIsUsed(token, question: question))
                }
            }
            HStack(spacing: 12) {
                Button("Clear") { builtSentence = [] }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CozyTheme.mutedCocoa)
                Button("Check") {
                    answer(builtSentence.joined(separator: " "), for: question)
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 11)
                .background(CozyTheme.forestMoss, in: Capsule())
                .disabled(builtSentence.count != question.sentenceAnswer.count || feedback != nil)
            }
        }
    }

    private func tokenIsUsed(_ token: String, question: LessonQuestion) -> Bool {
        let used = builtSentence.filter { $0 == token }.count
        let available = question.sentenceTokens.filter { $0 == token }.count
        return used >= available
    }

    private func completionView(for lesson: LessonUnit) -> some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "sparkles")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(CozyTheme.warmTerracotta)
            Text("Lesson complete")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoBrown)
            Text("\(correctCount) of \(lesson.questions.count) correct · \(successRate(for: lesson))% success")
                .font(.headline)
                .foregroundStyle(CozyTheme.mutedCocoa)
            ProgressView(value: Double(correctCount), total: Double(lesson.questions.count))
                .tint(CozyTheme.forestMoss)
                .padding(.horizontal, 40)
            Spacer()
            Button {
                level = min(level + 1, 5)
            } label: {
                Text(level < 5 ? "Continue to Level \(level + 1)" : "Practice Level 5 again")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .tint(CozyTheme.forestMoss)
            .padding(.horizontal, 28)
            Button("Back to lessons") { dismiss() }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(CozyTheme.mutedCocoa)
                .padding(.bottom, 24)
        }
        .onAppear(perform: onComplete)
    }

    private func successRate(for lesson: LessonUnit) -> Int {
        guard !lesson.questions.isEmpty else { return 0 }
        return Int((Double(correctCount) / Double(lesson.questions.count) * 100).rounded())
    }

    private func loadLesson() async {
        isLoading = true
        loadingError = nil
        lesson = nil
        questionIndex = 0
        correctCount = 0
        builtSentence = []
        feedback = nil
        do {
            let generator = LessonGenerator(modelContainer: modelContext.container)
            lesson = try await generator.generateLesson(
                themeID: lessonID,
                title: lessonTitle,
                level: LessonLevel(number: min(max(level, 1), 5))
            )
        } catch {
            loadingError = error.localizedDescription
        }
        isLoading = false
    }

    private func answer(_ response: String, for question: LessonQuestion) {
        guard feedback == nil else { return }
        let normalizedResponse = response
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
        let expected: String
        let isCorrect: Bool
        if question.type == .sentenceBuilding {
            expected = question.sentenceAnswer.joined(separator: " ")
            isCorrect = normalizedResponse == expected
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
        } else {
            expected = question.swedish
            isCorrect = normalizedResponse == expected
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
        }
        if isCorrect { correctCount += 1 }
        if let savedWord = savedWords.first(where: { $0.id == question.targetWordID }) {
            if isCorrect {
                savedWord.difficultyScore = max(0, savedWord.difficultyScore - 0.08)
                let intervalDays = savedWord.difficultyScore < 0.25 ? 7 : 3
                savedWord.nextReviewDate = Calendar.current.date(
                    byAdding: .day,
                    value: intervalDays,
                    to: Date()
                ) ?? Date()
            } else {
                savedWord.difficultyScore = min(1, savedWord.difficultyScore + 0.12)
                savedWord.nextReviewDate = Date()
            }
            try? modelContext.save()
        }
        feedback = (isCorrect, expected)
        Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard feedback != nil else { return }
            feedback = nil
            builtSentence = []
            questionIndex += 1
        }
    }

    private func speakListeningPromptIfNeeded() {
        guard let question = currentQuestion, question.type == .listening else { return }
        speak(question.swedish)
    }

    private func speak(_ text: String) {
        SwedishSpeechService.shared.speak(text)
    }
}

// MARK: - FEEDBACK BANNER
struct FeedbackBanner: View {
    let isCorrect: Bool
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(isCorrect ? CozyTheme.forestMoss : CozyTheme.warmTerracotta)
            Text(isCorrect ? "Bra jobbat! (Great job!)" : "Inte riktigt! (Not quite)")
                .font(.headline.weight(.semibold))
                .foregroundStyle(CozyTheme.espressoBrown)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24))
        
        .shadow(color: CozyTheme.espressoBrown.opacity(0.08), radius: 14, x: 0, y: 6)
        .padding(.horizontal, 18)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 24)
    }
}

// MARK: - FINISH VIEW
struct FinishView: View {
    let score: Int
    let total: Int
    let onComplete: () -> Void

    var body: some View {
        VStack(spacing: 26) {
            Spacer()

            ZStack {
                Circle().fill(CozyTheme.honeyAmber.opacity(0.2)).frame(width: 88, height: 88)
                Image(systemName: "sparkles")
                    .font(.system(size: 38, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(CozyTheme.warmTerracotta)
            }

            VStack(spacing: 6) {
                Text("Lektion Klar! 🎉")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(CozyTheme.espressoBrown)
                Text("\(score) of \(total) correct")
                    .font(.title3)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }

            ZStack {
                Circle().stroke(CozyTheme.toastedAlmond.opacity(0.6), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: total > 0 ? CGFloat(score) / CGFloat(total) : 0)
                    .stroke(CozyTheme.forestMoss, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.easeOut(duration: 0.8), value: score)
                Text("\(total > 0 ? Int((Double(score) / Double(total)) * 100) : 0)%")
                    .font(.title2.bold())
                    .foregroundStyle(CozyTheme.espressoBrown)
            }
            .frame(width: 115, height: 115)
            .padding()
            .background(CozyTheme.linenCream, in: Circle())
            
            .shadow(color: CozyTheme.espressoBrown.opacity(0.06), radius: 10, x: 0, y: 4)

            Spacer()

            Button(action: onComplete) {
                Text("Back to Home")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
            }
            .buttonStyle(.borderedProminent)
            .tint(CozyTheme.forestMoss)
            .padding(.horizontal, 36)
            .padding(.bottom, 38)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct CustomFlashcardForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var swedishWord = ""
    @State private var englishMeaning = ""
    @State private var pronunciation = ""
    @State private var saveError: String?

    let onAdd: (SwedishWord) -> Void

    private var canSave: Bool {
        !swedishWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !englishMeaning.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Add a Swedish word and its meaning. We’ll find a matching picture when you’re online.")
                            .font(.subheadline)
                            .foregroundStyle(CozyTheme.mutedCocoa)

                        TextField("Swedish word", text: $swedishWord)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .customFlashcardFieldStyle()
                            .accessibilityLabel("Swedish word")

                        TextField("English meaning", text: $englishMeaning)
                            .textInputAutocapitalization(.sentences)
                            .customFlashcardFieldStyle()
                            .accessibilityLabel("English meaning")

                        TextField("Pronunciation (optional)", text: $pronunciation)
                            .textInputAutocapitalization(.never)
                            .customFlashcardFieldStyle()
                            .accessibilityLabel("Pronunciation, optional")

                        if let saveError {
                            Text(saveError)
                                .font(.footnote)
                                .foregroundStyle(CozyTheme.warmTerracotta)
                                .accessibilityLabel("Error: \(saveError)")
                        }

                        Button {
                            saveFlashcard()
                        } label: {
                            Label("Add flashcard", systemImage: "plus.circle.fill")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CozyTheme.forestMoss)
                        .disabled(!canSave)
                    }
                    .padding(20)
                }
            }
            .navigationTitle("New flashcard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(CozyTheme.forestMoss)
                }
            }
        }
    }

    private func saveFlashcard() {
        let newWord = SwedishWord(
            text: swedishWord.trimmingCharacters(in: .whitespacesAndNewlines),
            translation: englishMeaning.trimmingCharacters(in: .whitespacesAndNewlines),
            phoneticGuide: pronunciation.trimmingCharacters(in: .whitespacesAndNewlines),
            audioFileName: "",
            lessonID: "custom",
            isBookmarked: true
        )
        modelContext.insert(newWord)
        do {
            try modelContext.save()
            onAdd(newWord)
            dismiss()
        } catch {
            modelContext.delete(newWord)
            saveError = "Couldn’t save this flashcard. Please try again."
        }
    }
}

private extension View {
    func customFlashcardFieldStyle() -> some View {
        padding(.horizontal, 14)
            .padding(.vertical, 13)
            .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(CozyTheme.surfaceOutline))
    }
}

private struct FlashcardArtworkView: View {
    let word: SwedishWord
    var height: CGFloat = 180
    var showsSourceLink = true
    @State private var artwork: UIImage?
    @State private var sourceURL: URL?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: height)
                    .clipped()
            } else {
                ZStack {
                    LinearGradient(
                        colors: [CozyTheme.honeyAmber.opacity(0.35), CozyTheme.softOlive.opacity(0.25)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Text(FlashcardEmoji.forWord(word))
                        .font(.system(size: 82))
                        .accessibilityHidden(true)
                }
            }

            if showsSourceLink, let sourceURL {
                Link(destination: sourceURL) {
                    Label("Image source & license", systemImage: "info.circle")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(10)
                .accessibilityLabel("Open Wikimedia Commons image source and license")
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .clipped()
        .task(id: word.id) {
            guard word.lessonID == "custom" || word.lessonID == "dictionary" else { return }
            let result = await FlashcardArtworkStore.loadOrFetch(for: word)
            artwork = result.image
            sourceURL = result.sourceURL
        }
    }
}

private enum FlashcardEmoji {
    static func forWord(_ word: SwedishWord) -> String {
        let context = "\(word.text) \(word.translation)"
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))

        let matches: [([String], String)] = [
            (["apple", "fruit", "apples"], "🍎"), (["coffee", "kaffe", "cafe", "fika"], "☕️"),
            (["bread", "brod", "toast"], "🍞"), (["food", "meal", "eat", "mat"], "🍽️"),
            (["water", "vatten", "drink"], "💧"), (["dog", "hund", "puppy"], "🐕"),
            (["cat", "katt", "kitten"], "🐈"), (["house", "home", "hus", "room"], "🏠"),
            (["book", "bok", "read", "language"], "📚"), (["sun", "sol", "weather"], "☀️"),
            (["rain", "regn", "storm"], "🌧️"), (["snow", "sno", "winter", "ice"], "❄️"),
            (["car", "bil", "drive"], "🚗"), (["train", "tag", "travel", "journey"], "🚆"),
            (["tree", "trad", "forest", "skog"], "🌳"), (["flower", "blomma", "plant"], "🌷"),
            (["love", "alska", "heart"], "❤️"), (["family", "familj", "mother", "father"], "👨‍👩‍👧"),
            (["school", "skola", "study", "learn"], "🏫"), (["music", "musik", "song"], "🎵"),
            (["happy", "glad", "joy"], "😊"), (["sad", "ledsen", "cry"], "😢"),
            (["work", "job", "arbete"], "💼"), (["money", "pengar", "buy", "shop"], "🛍️")
        ]

        return matches.first { item in
            item.0.contains { keyword in context.contains(keyword) }
        }?.1 ?? "💬"
    }
}

@MainActor
enum FlashcardArtworkStore {
    struct Result {
        let image: UIImage?
        let sourceURL: URL?
    }

    private struct SearchResponse: Decodable {
        struct Query: Decodable {
            struct Page: Decodable {
                struct ImageInfo: Decodable {
                    let thumburl: URL?
                    let descriptionurl: URL?
                }

                let imageinfo: [ImageInfo]?
            }

            let pages: [String: Page]?
        }

        let query: Query?
    }

    private static var artworkDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FlashcardArtwork", isDirectory: true)
    }

    static func deleteArtwork(for word: SwedishWord) {
        let imageFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).image")
        let sourceFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).source")
        try? FileManager.default.removeItem(at: imageFile)
        try? FileManager.default.removeItem(at: sourceFile)
    }

    static func loadOrFetch(for word: SwedishWord) async -> Result {
        let imageFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).image")
        let sourceFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).source")
        if let data = try? Data(contentsOf: imageFile), let image = UIImage(data: data) {
            let source = try? String(contentsOf: sourceFile, encoding: .utf8)
            return Result(image: image, sourceURL: source.flatMap(URL.init(string:)))
        }

        let searchTerm = word.translation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? word.text
            : word.translation
        guard var components = URLComponents(string: "https://commons.wikimedia.org/w/api.php") else {
            return Result(image: nil, sourceURL: nil)
        }
        components.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "generator", value: "search"),
            URLQueryItem(name: "gsrsearch", value: searchTerm),
            URLQueryItem(name: "gsrnamespace", value: "6"),
            URLQueryItem(name: "gsrlimit", value: "1"),
            URLQueryItem(name: "prop", value: "imageinfo"),
            URLQueryItem(name: "iiprop", value: "url"),
            URLQueryItem(name: "iiurlwidth", value: "600"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let apiURL = components.url else { return Result(image: nil, sourceURL: nil) }

        do {
            var request = URLRequest(url: apiURL)
            request.setValue("SwedishLanguageApp/1.0 (flashcard images)", forHTTPHeaderField: "User-Agent")
            let (responseData, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                return Result(image: nil, sourceURL: nil)
            }
            let search = try JSONDecoder().decode(SearchResponse.self, from: responseData)
            guard
                let imageInfo = search.query?.pages?.values.first?.imageinfo?.first,
                let thumbnailURL = imageInfo.thumburl,
                let sourceURL = imageInfo.descriptionurl
            else {
                return Result(image: nil, sourceURL: nil)
            }

            let (imageData, imageResponse) = try await URLSession.shared.data(from: thumbnailURL)
            guard
                (imageResponse as? HTTPURLResponse)?.statusCode == 200,
                imageData.count <= 5_000_000,
                !Task.isCancelled,
                let image = UIImage(data: imageData)
            else {
                return Result(image: nil, sourceURL: nil)
            }

            try FileManager.default.createDirectory(at: artworkDirectory, withIntermediateDirectories: true)
            try imageData.write(to: imageFile, options: .atomic)
            try sourceURL.absoluteString.write(to: sourceFile, atomically: true, encoding: .utf8)
            return Result(image: image, sourceURL: sourceURL)
        } catch {
            return Result(image: nil, sourceURL: nil)
        }
    }
}

#Preview {
    MainTabView()
        .modelContainer(for: [SwedishWord.self, UserStats.self, StudyTheme.self], inMemory: true)
}

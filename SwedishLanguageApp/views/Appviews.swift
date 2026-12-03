import SwiftUI
import Speech
import SwiftData
import UIKit
import Foundation
import AVFoundation
import FoundationModels
import Combine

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
                .font(.system(size: 18, weight: .semibold, design: .default))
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

    /// Convert a JSON accent color name to a CozyTheme Color.
    static func color(from name: String) -> Color {
        switch name {
        case "forestMoss": return forestMoss
        case "softOlive": return softOlive
        case "warmTerracotta": return warmTerracotta
        case "honeyAmber": return honeyAmber
        case "mutedClay": return mutedClay
        case "warmOat": return warmOat
        case "toastedAlmond": return toastedAlmond
        default: return forestMoss
        }
    }
}

struct CozyNavigationTitle: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 27, weight: .bold, design: .default))
            .tracking(-0.35)
            .foregroundStyle(CozyTheme.espressoBrown)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct HeaderView<TitleContent: View, TrailingContent: View>: View {
    @ViewBuilder let titleContent: TitleContent
    @ViewBuilder let trailingContent: TrailingContent
    let showsStudyTimer: Bool

    init(title: String, showsStudyTimer: Bool = true, @ViewBuilder trailingContent: () -> TrailingContent) where TitleContent == CozyNavigationTitle {
        self.titleContent = CozyNavigationTitle(title: title)
        self.showsStudyTimer = showsStudyTimer
        self.trailingContent = trailingContent()
    }

    init(showsStudyTimer: Bool = true, @ViewBuilder titleContent: () -> TitleContent, @ViewBuilder trailingContent: () -> TrailingContent) {
        self.titleContent = titleContent()
        self.showsStudyTimer = showsStudyTimer
        self.trailingContent = trailingContent()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                titleContent
                    .layoutPriority(1)
                if showsStudyTimer {
                    StudyTimerHeaderPill()
                        .transition(.scale.combined(with: .opacity))
                }
                trailingContent
            }
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: showsStudyTimer)
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 14)
        }
        .background(CozyTheme.surface.ignoresSafeArea(edges: .top))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.035), radius: 7, x: 0, y: 3)
    }
}

@MainActor
final class StudyTimerModel: ObservableObject {
    struct Preset: Identifiable {
        let minutes: Int
        var id: Int { minutes }
        var seconds: Int { minutes * 60 }
        var label: String { "\(minutes) min" }
    }

    let presets = [Preset(minutes: 5), Preset(minutes: 10), Preset(minutes: 15), Preset(minutes: 25)]
    @Published var selectedMinutes = 10
    @Published var totalSeconds = 10 * 60
    @Published var remainingSeconds = 10 * 60
    @Published var isRunning = false
    private var timer: Timer?

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return Double(totalSeconds - remainingSeconds) / Double(totalSeconds)
    }

    var timeString: String {
        let m = remainingSeconds / 60
        let s = remainingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    var isFinished: Bool { remainingSeconds == 0 && !isRunning && totalSeconds > 0 && progress >= 1 }

    func selectPreset(_ minutes: Int) {
        guard !isRunning else { return }
        selectedMinutes = minutes
        totalSeconds = minutes * 60
        remainingSeconds = totalSeconds
    }

    func toggle() {
        if remainingSeconds == 0 { remainingSeconds = totalSeconds }
        isRunning ? pause() : start()
    }

    func start() {
        guard remainingSeconds > 0 else { return }
        isRunning = true
        timer?.invalidate()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isRunning else { return }
                if self.remainingSeconds > 0 { self.remainingSeconds -= 1 }
                if self.remainingSeconds == 0 { self.pause() }
            }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func pause() {
        isRunning = false
        timer?.invalidate()
        timer = nil
    }

    func reset() {
        pause()
        remainingSeconds = totalSeconds
    }

    deinit { timer?.invalidate() }
}
struct StudyTimerHeaderPill: View {
    @EnvironmentObject var model: StudyTimerModel
    @State private var glow = false

    private var pillGreen: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.24, green: 0.38, blue: 0.29, alpha: 1)
                : UIColor(red: 0.32, green: 0.44, blue: 0.34, alpha: 1)
        })
    }

    private var shouldShow: Bool {
        model.isRunning || model.remainingSeconds != model.totalSeconds
    }

    var body: some View {
        if shouldShow {
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .stroke(Color.white.opacity(0.22), lineWidth: 2.5)
                    Circle()
                        .trim(from: 0, to: model.progress)
                        .stroke(
                            Color.white.opacity(model.isRunning ? 0.95 : 0.8),
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.25), value: model.progress)

                    if model.isRunning {
                        Circle()
                            .fill(CozyTheme.honeyAmber)
                            .frame(width: 4, height: 4)
                            .opacity(glow ? 1 : 0.35)
                    }
                }
                .frame(width: 18, height: 18)

                Text(model.timeString)
                    .font(.system(size: 14, weight: .bold, design: .default))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.2), value: model.remainingSeconds)
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(pillGreen, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(Color.white.opacity(model.isRunning && glow ? 0.18 : 0.10), lineWidth: 1)
            )
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
            .onAppear { updateGlow() }
            .onChange(of: model.isRunning) { _, _ in updateGlow() }
            .accessibilityLabel("Fokus \(model.timeString)")
        }
    }

    private func updateGlow() {
        if model.isRunning {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                glow = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.2)) {
                glow = false
            }
        }
    }
}

struct ProfileNavigationButton: View {
    private var pillGreen: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.24, green: 0.38, blue: 0.29, alpha: 1)
                : UIColor(red: 0.32, green: 0.44, blue: 0.34, alpha: 1)
        })
    }

    var body: some View {
        NavigationLink {
            ProfileView()
        } label: {
            Image(systemName: "person.fill")
                .font(.system(size: 22, weight: .semibold, design: .default))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(pillGreen, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.10)))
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
    /// Lessons that ship with the app. New themes can be added in LessonThemes.json
    /// without touching Swift, and they are merged in automatically.
    static let builtIn: [LessonCatalogue] = [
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

    static let builtInSubcategories: [LessonCatalogue] = [
        LessonCatalogue(id: "freetime_hobbies", title: "Hobbies",      subtitle: "Everyday pastimes",   iconName: "paintpalette.fill", accentColor: CozyTheme.softOlive,     subcategoryIDs: []),
        LessonCatalogue(id: "freetime_sports",  title: "Sports",       subtitle: "Active vocabulary",   iconName: "soccerball",        accentColor: CozyTheme.forestMoss,    subcategoryIDs: []),
        LessonCatalogue(id: "freetime_music",   title: "Music & Arts", subtitle: "Creative vocabulary", iconName: "music.note",        accentColor: CozyTheme.warmTerracotta, subcategoryIDs: []),
    ]

    /// Always reads the current JSON catalogue so themes added later show up.
    static var all: [LessonCatalogue] {
        let builtInIDs = Set(builtIn.map(\.id))
        let dynamicLessons = LessonThemeLoader.shared.toLessonCatalogues()
            .filter { !builtInIDs.contains($0.id) }
        return builtIn + dynamicLessons
    }

    static var subcategories: [LessonCatalogue] {
        let builtInIDs = Set(builtInSubcategories.map(\.id))
        let dynamicLessons = LessonThemeLoader.shared.toLessonCatalogues()
            .filter {
                ["weather_seasons", "shopping_clothes", "restaurant_food", "freetime_hobbies", "freetime_sports", "freetime_music"].contains($0.id)
            }
            .filter { !builtInIDs.contains($0.id) }
        return builtInSubcategories + dynamicLessons
    }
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
        let weather: [(String, String, String)] = [
            ("Regn",     "Rain",        "/rejn/"),
            ("Snö",      "Snow",        "/snoe/"),
            ("Sol",      "Sun",        "/sool/"),
            ("Molnigt",  "Cloudy",      "/moln-igt/"),
            ("Vind",     "Wind",        "/veend/"),
            ("Kallt",    "Cold",        "/kalt/"),
            ("Varmt",    "Warm",        "/varmt/"),
            ("Åska",     "Thunderstorm", "/oh-ska/"),
            ("Dimma",    "Fog",         "/dim-ma/"),
            ("Is",       "Ice",         "/ees/"),
        ]
        let shopping: [(String, String, String)] = [
            ("Butik",    "Shop",        "/boo-tik/"),
            ("Pengar",   "Money",       "/pen-gar/"),
            ("Pris",     "Price",       "/preis/"),
            ("Dyr",      "Expensive",   "/deer/"),
            ("Billig",   "Cheap",       "/bil-li/"),
            ("Kvitto",   "Receipt",     "/kvit-to/"),
            ("Kort",     "Card",        "/koort/"),
            ("Kontanter","Cash",        "/kon-tan-ter/"),
            ("Erbjudande","Sale",        "/er-boo-yan-de/"),
            ("Storlek",  "Size",        "/stor-lek/"),
        ]
        let restaurant: [(String, String, String)] = [
            ("Bord",     "Table",       "/boord/"),
            ("Meny",     "Menu",        "/men-y/"),
            ("Vatten",   "Water",       "/vat-en/"),
            ("Kaffe",    "Coffee",      "/kaf-eh/"),
            ("Macka",    "Sandwich",    "/mak-ah/"),
            ("Räkning",  "The bill",    "/rek-ning/"),
            ("Servitör", "Waiter",      "/se-vi-ter/"),
            ("Bokning",  "Reservation", "/book-ning/"),
            ("Tallrik",  "Plate",       "/tal-rik/"),
            ("Bestick",  "Cutlery",     "/be-stick/"),
        ]
        let clothing: [(String, String, String)] = [
            ("Skjorta",  "Shirt",       "/shyor-ta/"),
            ("Byxor",    "Trousers",    "/byx-or/"),
            ("Klänning", "Dress",       "/kle-ning/"),
            ("Jacka",    "Jacket",      "/jak-ka/"),
            ("Skor",     "Shoes",       "/skor/"),
            ("Strumpor", "Socks",       "/strum-por/"),
            ("Hatt",     "Hat",         "/hat/"),
            ("Vantar",   "Gloves",      "/van-tar/"),
            ("Sjal",     "Scarf",       "/sjal/"),
            ("Bälte",    "Belt",        "/bel-te/"),
        ]
        let colors: [(String, String, String)] = [
            ("Röd",      "Red",         "/roed/"),
            ("Blå",      "Blue",        "/blo/"),
            ("Grön",     "Green",       "/gron/"),
            ("Gul",      "Yellow",      "/gool/"),
            ("Svart",    "Black",       "/svart/"),
            ("Vit",      "White",       "/vit/"),
            ("Orange",   "Orange",      "/or-an-ge/"),
            ("Rosa",     "Pink",        "/ro-sa/"),
            ("Lila",     "Purple",      "/lee-la/"),
            ("Brun",     "Brown",       "/broon/"),
        ]
        let time: [(String, String, String)] = [
            ("Timme",    "Hour",        "/tim-me/"),
            ("Minut",    "Minute",      "/mi-nut/"),
            ("Sekund",   "Second",      "/se-kund/"),
            ("Morgon",   "Morning",     "/mor-gon/"),
            ("Kväll",    "Evening",     "/kve-ll/"),
            ("Natt",     "Night",       "/nat/"),
            ("Idag",     "Today",       "/i-dag/"),
            ("Imorgon",  "Tomorrow",    "/im-mor-gon/"),
            ("Igår",     "Yesterday",   "/i-goar/"),
            ("Vecka",    "Week",        "/vek-ka/"),
        ]
        let home: [(String, String, String)] = [
            ("Hus",      "House",       "/hoos/"),
            ("Lägenhet", "Apartment",   "/leh-gen-het/"),
            ("Rum",      "Room",        "/room/"),
            ("Kök",      "Kitchen",     "/shuk/"),
            ("Sovrum",   "Bedroom",     "/soov-room/"),
            ("Badrum",   "Bathroom",    "/bad-room/"),
            ("Stol",     "Chair",       "/stol/"),
            ("Bord",     "Table",       "/boord/"),
            ("Säng",     "Bed",         "/seng/"),
            ("Lampa",    "Lamp",        "/lam-pa/"),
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
             + make(weather,          id: "weather")
             + make(shopping,         id: "shopping")
             + make(restaurant,       id: "restaurant")
             + make(clothing,         id: "clothing")
             + make(colors,           id: "colors")
             + make(time,             id: "time")
             + make(home,             id: "home")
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
    @StateObject private var studyTimer = StudyTimerModel()

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Dictionary", systemImage: "character.book.closed.fill", value: 0) {
                DictionaryView { headword in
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
        .toolbarBackground(CozyTheme.linenCream, for: .tabBar)
        .toolbarBackground(isTutorComposerFocused ? .hidden : .visible, for: .tabBar)
        .environmentObject(studyTimer)
        .onChange(of: selectedTab) { _, _ in
            isTutorComposerFocused = false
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
                    .font(.system(size: 20, weight: .semibold, design: .default))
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
                                            .font(.system(size: 18, weight: .semibold, design: .default))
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
                                        .font(.system(size: 18, weight: .semibold, design: .default))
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
            .sheet(isPresented: $showingTips) {
                GrammarTipsView()
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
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
                AppBackground()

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
                    .padding(.top, 16)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                HeaderView(title: "Grammar Tips") {
                    EmptyView()
                }
            }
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
                        .font(.system(size: 17, weight: .semibold, design: .default))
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
                            .font(.system(size: 30, weight: .bold, design: .default))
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
                            Label("Be Agneta förklara den här grammatiken", systemImage: "sparkles")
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
    let folderName: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @State private var showingAddFlashcard = false
    @State private var showingFolderPicker = false
    @State private var showingNewFolderPrompt = false
    @State private var newFolderName = ""
    @State private var studyWords: [SwedishWord]
    @State private var currentIndex = 0
    @State private var isShowingTranslation = false
    @AppStorage("flashcards.imageOnlyMode") private var picturePreviewMode = false
    @State private var isShowingPicturePreview = false
    @State private var isShowingCardText = true
    @State private var offset: CGFloat = 0
    @State private var dragOffset: CGFloat = 0
    @State private var isAnimatingCardTransition = false
    @State private var suppressNextCardTap = false
    @State private var isDone = false
    @State private var showingClearConfirmation = false
    @State private var showingDeleteFolderConfirmation = false
    @State private var savedFlashcardSets: [String: [String]] = Self.loadSavedSets()
    @State private var isLoadingFlashcards = true

    init(words: [SwedishWord], folderName: String? = nil) {
        self.words = words
        self.folderName = folderName
        _studyWords = State(initialValue: words)
        let startsInPicturePreview = UserDefaults.standard.bool(forKey: "flashcards.imageOnlyMode")
        _isShowingPicturePreview = State(initialValue: startsInPicturePreview)
        _isShowingCardText = State(initialValue: !startsInPicturePreview)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                if isLoadingFlashcards && !studyWords.isEmpty {
                    VStack(spacing: 16) {
                        ProgressView()
                            .controlSize(.large)
                            .tint(CozyTheme.forestMoss)
                        Text("Flashcards are loading")
                            .font(.title3.bold())
                            .foregroundStyle(CozyTheme.espressoBrown)
                        Text("Getting your card images ready…")
                            .font(.subheadline)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if studyWords.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "bookmark.slash")
                            .font(.system(size: 48, weight: .semibold, design: .default))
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
                            .font(.system(size: 56, weight: .semibold, design: .default))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(CozyTheme.forestMoss)
                        Text("All done!").font(.system(size: 28, weight: .bold, design: .default)).foregroundStyle(CozyTheme.espressoBrown)
                        Text("You reviewed all \(studyWords.count) bookmarked word\(studyWords.count == 1 ? "" : "s").")
                            .font(.subheadline).foregroundStyle(CozyTheme.mutedCocoa)
                        Spacer()
                        Button("Add a Word") {
                            showingAddFlashcard = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CozyTheme.forestMoss)
                        Button("Start Over") {
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                                studyWords.shuffle()
                                currentIndex = 0
                                isShowingTranslation = false
                                isShowingPicturePreview = picturePreviewMode
                                isShowingCardText = !picturePreviewMode
                                offset = 0
                                dragOffset = 0
                                isAnimatingCardTransition = false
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
                            Button {
                                setPicturePreview(!isShowingPicturePreview)
                            } label: {
                                Image(systemName: isShowingPicturePreview ? "eye.slash" : "eye")
                                    .font(.system(size: 18, weight: .semibold, design: .default))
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

                        ProgressView(
                            value: Double(currentIndex + 1),
                            total: Double(max(studyWords.count, 1))
                        )
                            .tint(CozyTheme.honeyAmber)
                            .padding(.horizontal, 18)

                        Spacer(minLength: 4)

                        Button {
                            guard !suppressNextCardTap else { return }
                            let isChangingPicturePreview = isShowingPicturePreview || (picturePreviewMode && isShowingTranslation)
                            withAnimation(isChangingPicturePreview ? .easeInOut(duration: 0.3) : .spring(response: 0.44, dampingFraction: 0.9)) {
                                if isShowingPicturePreview {
                                    isShowingPicturePreview = false
                                    isShowingCardText = false
                                    isShowingTranslation = true
                                    revealCardTextAfterPreview()
                                    SwedishSpeechService.shared.speak(studyWords[currentIndex].text)
                                } else if picturePreviewMode && isShowingTranslation {
                                    isShowingCardText = false
                                    isShowingPicturePreview = true
                                    isShowingTranslation = false
                                } else {
                                    let isRevealingAnswer = !isShowingTranslation
                                    isShowingTranslation.toggle()
                                    if isRevealingAnswer {
                                        SwedishSpeechService.shared.speak(studyWords[currentIndex].text)
                                    }
                                }
                            }
                        } label: {
                            VStack(spacing: 0) {
                                let imageHeight: CGFloat = isShowingPicturePreview
                                    ? 360
                                    : (isShowingTranslation ? 220 : 136)

                                FlashcardArtworkView(
                                    word: studyWords[currentIndex],
                                    showsSourceLink: true
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: imageHeight)
                                .clipShape(
                                    FlashcardImageClipShape(
                                        isFullPreview: isShowingPicturePreview
                                    )
                                )

                                if isShowingCardText && !isShowingPicturePreview {
                                    VStack(spacing: 10) {
                                        Text(isShowingTranslation ? "Answer" : "Tap to reveal translation")
                                            .font(.caption.bold())
                                            .foregroundStyle(CozyTheme.warmTerracotta)
                                            .textCase(.uppercase)
                                            .tracking(1.4)
                                        Text(studyWords[currentIndex].text)
                                            .font(.system(size: 42, weight: .bold, design: .default))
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
                                    .transition(.identity)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(
                                height: isShowingPicturePreview
                                    ? 360
                                    : (isShowingTranslation ? 400 : 300),
                                alignment: .top
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(
                            isShowingPicturePreview
                                ? "Picture preview. Tap to reveal answer"
                                : "Flashcard for \(studyWords[currentIndex].text)"
                        )
                        .accessibilityHint("Tap the card to reveal or hide the translation")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .background {
                            FlashcardCardShape(isFullPicturePreview: isShowingPicturePreview)
                                .fill(isShowingPicturePreview ? Color.clear : CozyTheme.linenCream)
                                .shadow(
                                    color: CozyTheme.espressoBrown.opacity(0.08),
                                    radius: 14,
                                    x: 0,
                                    y: 6
                                )
                        }
                        .clipShape(FlashcardCardShape(isFullPicturePreview: isShowingPicturePreview))
                        .contentShape(Rectangle())
                        .padding(.horizontal, 18)
                        .accessibilityHint("Swipe left for the next card or right for the previous card")
                        .highPriorityGesture(
                            DragGesture(minimumDistance: 5)
                                .onChanged { value in
                                    guard !isAnimatingCardTransition else { return }
                                    let horizontal = value.translation.width
                                    if abs(horizontal) > 10 {
                                        suppressNextCardTap = true
                                    }
                                    let isPullingPastFirst = currentIndex == 0 && horizontal > 0
                                    let isPullingPastLast = currentIndex == studyWords.count - 1 && horizontal < 0
                                    let newOffset = (isPullingPastFirst || isPullingPastLast)
                                        ? horizontal * 0.24
                                        : horizontal
                                    dragOffset = newOffset
                                }
                                .onEnded { value in
                                    let horizontal = value.translation.width
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                        suppressNextCardTap = false
                                    }
                                    guard abs(horizontal) > 52,
                                          abs(horizontal) > abs(value.translation.height) * 1.05 else {
                                        withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                                            dragOffset = 0
                                        }
                                        return
                                    }
                                    if horizontal < 0 {
                                        if currentIndex < studyWords.count - 1 {
                                            swipeCard(direction: 1)
                                        } else {
                                            dragOffset = 0
                                            withAnimation(.spring(response: 0.5, dampingFraction: 0.84)) {
                                                isDone = true
                                            }
                                        }
                                    } else if currentIndex > 0 {
                                        swipeCard(direction: -1)
                                    } else {
                                        withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                                            dragOffset = 0
                                        }
                                    }
                                }
                        )
                        .offset(x: offset + dragOffset)
                        .zIndex(1)
                        .onChange(of: currentIndex) { _, _ in
                            isShowingTranslation = false
                            isShowingPicturePreview = picturePreviewMode
                            isShowingCardText = !picturePreviewMode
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
            .navigationTitle(folderName ?? "Flashcards")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        if !studyWords.isEmpty {
                            Button(role: .destructive, action: removeCurrentCard) {
                                Label("Remove This Card", systemImage: "bookmark.slash")
                            }
                            if let folderName {
                                Button(role: .destructive) {
                                    showingDeleteFolderConfirmation = true
                                } label: {
                                    Label("Delete Folder", systemImage: "folder.badge.minus")
                                }
                            } else {
                                Button(role: .destructive) {
                                    showingClearConfirmation = true
                                } label: {
                                    Label("Clear All Flashcards", systemImage: "trash")
                                }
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
                            showingFolderPicker = true
                        } label: {
                            Image(systemName: "folder.badge.plus")
                                .font(.title3)
                                .foregroundStyle(CozyTheme.forestMoss)
                        }
                        .disabled(studyWords.isEmpty)
                        .accessibilityLabel("Add all flashcards to a folder")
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
                    if let folderName {
                        savedFlashcardSets[folderName, default: []].append(newWord.id.uuidString)
                        if let data = try? JSONEncoder().encode(savedFlashcardSets) {
                            UserDefaults.standard.set(data, forKey: "flashcards.savedSets")
                        }
                    }
                    currentIndex = studyWords.count - 1
                    isShowingTranslation = false
                    isShowingPicturePreview = picturePreviewMode
                    isShowingCardText = !picturePreviewMode
                    isDone = false
                }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .confirmationDialog(
                "Add all flashcards to a folder",
                isPresented: $showingFolderPicker,
                titleVisibility: .visible
            ) {
                ForEach(savedFlashcardSets.keys.sorted(), id: \.self) { name in
                    Button(name) { addAllFlashcards(to: name) }
                }
                Button("Create New Folder") {
                    newFolderName = ""
                    showingNewFolderPrompt = true
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("New Flashcard Folder", isPresented: $showingNewFolderPrompt) {
                TextField("Folder name", text: $newFolderName)
                Button("Create and Add") {
                    let name = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    addAllFlashcards(to: name)
                }
                Button("Cancel", role: .cancel) {}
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
            .confirmationDialog(
                "Delete this flashcard folder?",
                isPresented: $showingDeleteFolderConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete Folder", role: .destructive, action: deleteCurrentFolder)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The folder will be removed. Its flashcards will remain in your saved words.")
            }
            .scrollContentBackground(.hidden)
        }
        .task(id: studyWords.count) {
            guard !studyWords.isEmpty else {
                isLoadingFlashcards = false
                return
            }
            isLoadingFlashcards = true
            isShowingPicturePreview = picturePreviewMode
            async let artworkPreload: Void = FlashcardArtworkStore.preload(for: studyWords)
            try? await Task.sleep(nanoseconds: 400_000_000)
            await artworkPreload
            isLoadingFlashcards = false
        }
        .onChange(of: words) { _, newWords in
            guard studyWords.isEmpty, !newWords.isEmpty else { return }
            studyWords = newWords
            currentIndex = 0
            isDone = false
            isShowingTranslation = false
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: isDone)
    }

    private func setPicturePreview(_ isEnabled: Bool) {
        if isEnabled {
            isShowingCardText = false
        }
        withAnimation(.easeInOut(duration: 0.3)) {
            picturePreviewMode = isEnabled
            isShowingPicturePreview = isEnabled
            isShowingTranslation = false
        }
        if !isEnabled {
            revealCardTextAfterPreview()
        }
    }

    private func revealCardTextAfterPreview() {
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !isShowingPicturePreview else { return }
            withAnimation(.easeIn(duration: 0.14)) {
                isShowingCardText = true
            }
        }
    }

    private static func loadSavedSets() -> [String: [String]] {
        guard let data = UserDefaults.standard.data(forKey: "flashcards.savedSets"),
              let sets = try? JSONDecoder().decode([String: [String]].self, from: data) else {
            return [:]
        }
        return sets
    }

    private func addAllFlashcards(to name: String) {
        guard !studyWords.isEmpty else { return }
        var ids = savedFlashcardSets[name, default: []]
        var savedIDs = Set(ids)
        for word in studyWords {
            word.isBookmarked = true
            if savedIDs.insert(word.id.uuidString).inserted {
                ids.append(word.id.uuidString)
            }
        }
        savedFlashcardSets[name] = ids
        if let data = try? JSONEncoder().encode(savedFlashcardSets) {
            UserDefaults.standard.set(data, forKey: "flashcards.savedSets")
        }
        try? modelContext.save()
    }

    private func deleteCurrentFolder() {
        guard let folderName else { return }
        let removedIDs = Set(savedFlashcardSets[folderName, default: []])
        savedFlashcardSets.removeValue(forKey: folderName)
        let idsStillInFolders = Set(savedFlashcardSets.values.flatMap { $0 })

        for word in words where removedIDs.contains(word.id.uuidString)
            && !idsStillInFolders.contains(word.id.uuidString) {
            FlashcardArtworkStore.deleteArtwork(for: word)
            if word.lessonID == "custom" || word.lessonID == "dictionary" {
                modelContext.delete(word)
            } else {
                word.isBookmarked = false
            }
        }

        if let data = try? JSONEncoder().encode(savedFlashcardSets) {
            UserDefaults.standard.set(data, forKey: "flashcards.savedSets")
        }
        try? modelContext.save()
        dismiss()
    }

    private func openSavedSet(named name: String) {
        guard let ids = savedFlashcardSets[name] else { return }
        let idSet = Set(ids)
        let savedWords = words.filter { idSet.contains($0.id.uuidString) }
        guard !savedWords.isEmpty else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
            studyWords = savedWords
            currentIndex = 0
            isShowingTranslation = false
            isShowingPicturePreview = picturePreviewMode
            isShowingCardText = !picturePreviewMode
            offset = 0
            dragOffset = 0
            isDone = false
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
        let exitDirection: CGFloat = direction > 0 ? -1 : 1
        withAnimation(.easeInOut(duration: 0.25)) {
            dragOffset = 0
            offset = exitDirection * 400
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            currentIndex = nextIndex
            isShowingTranslation = false
            isShowingPicturePreview = picturePreviewMode
            isShowingCardText = !picturePreviewMode
            offset = -exitDirection * 400
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                offset = 0
                isAnimatingCardTransition = false
            }
        }
    }
}

private struct SavedFlashcardSetsView: View {
    let sets: [String: [String]]
    let onOpen: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                if sets.isEmpty {
                    ContentUnavailableView(
                        "No saved sets yet",
                        systemImage: "folder",
                        description: Text("Add words from the dictionary to create a named set.")
                    )
                } else {
                    List {
                        ForEach(sets.keys.sorted(), id: \.self) { name in
                            Button {
                                onOpen(name)
                            } label: {
                                HStack(spacing: 14) {
                                    Image(systemName: "rectangle.stack.fill")
                                        .font(.title2)
                                        .foregroundStyle(CozyTheme.forestMoss)
                                        .frame(width: 42, height: 42)
                                        .background(CozyTheme.forestMoss.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(name)
                                            .font(.headline)
                                            .foregroundStyle(CozyTheme.espressoBrown)
                                        Text("\(sets[name, default: []].count) flashcards")
                                            .font(.subheadline)
                                            .foregroundStyle(CozyTheme.mutedCocoa)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(CozyTheme.mutedCocoa)
                                }
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(CozyTheme.surface)
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Saved Sets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(CozyTheme.forestMoss)
                }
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
                                            .font(.system(size: 25, weight: .medium, design: .default))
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
    @State private var showingGrammar = false
    @State private var spellingInput = ""
    @State private var speechTranscription = ""
    @State private var isListeningSpeech = false
    @State private var speechResult: String?
    @State private var speechPermissionRequested = false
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
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            HeaderView(title: lessonTitle) {
                HStack(spacing: 10) {
                    GrammarHeaderButton { showingGrammar = true }
                    ProfileNavigationButton()
                }
            }
        }
        .sheet(isPresented: $showingGrammar) {
            GrammarTipsView()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .task(id: level) {
            await loadLesson()
        }
        .onChange(of: questionIndex) { _, _ in
            speakListeningPromptIfNeeded()
            if currentQuestion?.type == .speaking && !speechPermissionRequested {
                Task {
                    _ = await SpeechRecognitionService.shared.requestPermission()
                    _ = await SpeechRecognitionService.shared.requestMicrophonePermission()
                    speechPermissionRequested = true
                }
            }
        }
        .onChange(of: isFinished) { _, finished in
            if finished {
                onComplete()
            }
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
                        .font(.system(size: 34, weight: .bold, design: .default))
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
                        .font(.system(size: 34, weight: .bold, design: .default))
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
                        .font(.system(size: 27, weight: .bold, design: .default))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.espressoBrown)
                    sentenceBuilder(question)
                case .speaking:
                    Text("Say the Swedish word out loud")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                    Text(question.english)
                        .font(.system(size: 34, weight: .bold, design: .default))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.espressoBrown)
                    SpeakingQuestionView(
                        targetWord: question.swedish,
                        transcription: $speechTranscription,
                        isListening: $isListeningSpeech,
                        result: $speechResult,
                        onAnswer: { correct in
                            self.answer(correct ? question.swedish : "", for: question)
                        }
                    )
                    .id(questionIndex)
                case .spelling:
                    Text("Spell the Swedish word")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                    Text(question.english)
                        .font(.system(size: 34, weight: .bold, design: .default))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.espressoBrown)
                    SpellingQuestionView(
                        targetWord: question.swedish,
                        input: $spellingInput,
                        onAnswer: { correct in
                            self.answer(correct ? question.swedish : "", for: question)
                        }
                    )
                    .id(questionIndex)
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
        let wordsToWorkOn = savedWords.filter { $0.lessonID == lessonID && $0.difficultyScore > 0.5 }
        return VStack(spacing: 16) {
            Spacer(minLength: 0)
            Image(systemName: "sparkles")
                .font(.system(size: 44, weight: .semibold, design: .default))
                .foregroundStyle(CozyTheme.warmTerracotta)
            Text("Lesson complete")
                .font(.system(size: 30, weight: .bold, design: .default))
                .foregroundStyle(CozyTheme.espressoBrown)
            Text("\(correctCount) of \(lesson.questions.count) correct · \(successRate(for: lesson))% success")
                .font(.headline)
                .foregroundStyle(CozyTheme.mutedCocoa)
            ProgressView(value: Double(correctCount), total: Double(lesson.questions.count))
                .tint(CozyTheme.forestMoss)
                .padding(.horizontal, 40)

            if !wordsToWorkOn.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Words to work on")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CozyTheme.warmTerracotta)
                        .textCase(.uppercase)
                        .tracking(1.2)
                    ForEach(wordsToWorkOn.prefix(5)) { word in
                        HStack {
                            Text(word.text)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CozyTheme.espressoBrown)
                            Spacer()
                            Text(word.translation)
                                .font(.subheadline)
                                .foregroundStyle(CozyTheme.mutedCocoa)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(CozyTheme.surfaceOutline))
                    }
                }
                .padding(.horizontal, 20)
            }

            Spacer(minLength: 0)
            Button {
                if level < 5 {
                    level += 1
                } else {
                    Task { await loadLesson() }
                }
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
            // Preload artwork images for lesson words using the scraper
            if let lesson {
                let wordIDs = lesson.questions.compactMap { $0.targetWordID }
                let wordsToLoad = savedWords.filter { wordIDs.contains($0.id) }
                await FlashcardArtworkStore.preload(for: wordsToLoad)
            }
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
        switch question.type {
        case .sentenceBuilding:
            expected = question.sentenceAnswer.joined(separator: " ")
            isCorrect = normalizedResponse == expected
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
        case .speaking:
            expected = question.swedish
            isCorrect = SpeechRecognitionService.shared.evaluateSpokenWord(response, against: question.swedish)
        case .spelling:
            expected = question.swedish
            isCorrect = normalizedResponse == expected
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
        default:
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
            spellingInput = ""
            speechTranscription = ""
            speechResult = nil
            isListeningSpeech = false
            SpeechRecognitionService.shared.stopListening()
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



// MARK: - SPEAKING QUESTION VIEW
private struct SpeakingQuestionView: View {
    let targetWord: String
    @Binding var transcription: String
    @Binding var isListening: Bool
    @Binding var result: String?
    var onAnswer: ((Bool) -> Void)? = nil
    @ObservedObject private var speech = SpeechRecognitionService.shared
    @State private var showResult = false
    @State private var resultMessage = ""
    @State private var hasEvaluated = false
    @State private var hintMessage: String?

    var body: some View {
        VStack(spacing: 16) {
            if speech.isListening {
                VStack(spacing: 10) {
                    Image(systemName: "mic.fill")
                        .font(.system(size: 46, weight: .light))
                        .foregroundStyle(CozyTheme.forestMoss)
                        .symbolEffect(.variableColor.iterative, options: .repeating)
                    Text("Lyssnar… säg ordet")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                    Text(speech.transcribedText.isEmpty ? "…" : speech.transcribedText)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 10)
                        .frame(minHeight: 44)
                        .background(CozyTheme.linenCream, in: Capsule())
                    Button {
                        speech.stopListening()
                    } label: {
                        Text("Klart")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CozyTheme.forestMoss)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 8)
                            .background(CozyTheme.forestMoss.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(CozyTheme.forestMoss.opacity(0.10), in: RoundedRectangle(cornerRadius: 20))
                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(CozyTheme.forestMoss.opacity(0.30)))
            } else if let result = result, showResult {
                HStack(spacing: 12) {
                    Image(systemName: result == "correct" ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(result == "correct" ? CozyTheme.forestMoss : CozyTheme.warmTerracotta)
                    Text(resultMessage)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24))
                .shadow(color: CozyTheme.espressoBrown.opacity(0.08), radius: 14, x: 0, y: 6)
            } else {
                Button {
                    transcription = ""
                    result = nil
                    showResult = false
                    hasEvaluated = false
                    hintMessage = nil
                    Task {
                        guard await speech.requestPermissions() else { return }
                        speech.startListening()
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "mic.fill")
                            .font(.headline)
                        Text("Tryck för att säga ordet")
                            .font(.headline.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(CozyTheme.forestMoss, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)

                if let message = hintMessage ?? speech.recognitionError {
                    Text(message)
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(CozyTheme.warmTerracotta)
                }

                Button("Hoppa över frågan") {
                    onAnswer?(false)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(CozyTheme.mutedCocoa)
                .buttonStyle(.plain)
            }
        }
        .onChange(of: speech.transcribedText) { _, newValue in
            transcription = newValue
        }
        .onChange(of: speech.isListening) { _, listening in
            isListening = listening
            guard !listening else { return }
            if speech.transcribedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if speech.recognitionError == nil {
                    hintMessage = "Jag hörde inget. Försök igen."
                }
            } else {
                evaluateIfPossible()
            }
        }
        .onDisappear {
            hasEvaluated = true
            speech.stopListening()
        }
    }

    private func evaluateIfPossible() {
        guard !hasEvaluated, result == nil else { return }
        let spoken = speech.transcribedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !spoken.isEmpty else { return }
        hasEvaluated = true
        let correct = speech.evaluateSpokenWord(spoken, against: targetWord)
        result = correct ? "correct" : "incorrect"
        resultMessage = correct
            ? "Rätt! Du sa \(targetWord)."
            : "Ordet är \(targetWord)."
        showResult = true
        onAnswer?(correct)
    }
}

// MARK: - SPELLING QUESTION VIEW
private struct SpellingQuestionView: View {
    let targetWord: String
    @Binding var input: String
    var onAnswer: ((Bool) -> Void)? = nil
    @State private var showResult = false
    @State private var resultMessage = ""

    var body: some View {
        VStack(spacing: 16) {
            if showResult {
                HStack(spacing: 12) {
                    Image(systemName: resultMessage.hasPrefix("Rätt") ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(resultMessage.hasPrefix("Rätt") ? CozyTheme.forestMoss : CozyTheme.warmTerracotta)
                    Text(resultMessage)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
                .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24))
                .shadow(color: CozyTheme.espressoBrown.opacity(0.08), radius: 14, x: 0, y: 6)
            } else {
                TextField("Skriv ordet på svenska", text: $input)
                    .font(.system(size: 32, weight: .bold, design: .default))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 18)
                    .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(CozyTheme.surfaceOutline))
                    .submitLabel(.done)
                    .onSubmit {
                        checkSpelling()
                    }

                Button {
                    checkSpelling()
                } label: {
                    Text("Kontrollera")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(CozyTheme.forestMoss, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
                .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("Hoppa över frågan") {
                    onAnswer?(false)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(CozyTheme.mutedCocoa)
                .buttonStyle(.plain)
            }
        }
        .onChange(of: targetWord) { _, _ in
            showResult = false
            resultMessage = ""
        }
    }

    private func checkSpelling() {
        let normalizedInput = input
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
        let normalizedTarget = targetWord
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "sv_SE"))
        let correct = normalizedInput == normalizedTarget
        resultMessage = correct
            ? "Rätt! Du stavade \(targetWord)."
            : "Fel. Ordet stavas \(targetWord)."
        showResult = true
        onAnswer?(correct)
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
                    .font(.system(size: 38, weight: .semibold, design: .default))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(CozyTheme.warmTerracotta)
            }

            VStack(spacing: 6) {
                Text("Lektion Klar! 🎉")
                    .font(.system(size: 28, weight: .bold, design: .default))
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
    @State private var resolvedSwedish = ""
    @State private var resolvedEnglish = ""
    @State private var translationDirection: TranslationDirection = .swedishToEnglish
    @FocusState private var focusedField: Field?

    private enum Field {
        case swedish
        case english
    }

    private enum TranslationDirection: String, CaseIterable, Identifiable {
        case swedishToEnglish = "Swedish → English"
        case englishToSwedish = "English → Swedish"

        var id: String { rawValue }
        var sourceLanguage: String { self == .swedishToEnglish ? "Swedish" : "English" }
        var targetLanguage: String { self == .swedishToEnglish ? "English" : "Swedish" }
    }
    @State private var pronunciation = ""
    @State private var isResolving = false
    @State private var imageOptions: [FlashcardArtworkStore.ArtworkOption] = []
    @State private var selectedImageIndex = 0
    @State private var isLoadingImageOptions = false
    @State private var saveError: String?

    let onAdd: (SwedishWord) -> Void

    private var canSave: Bool {
        !resolvedSwedish.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !resolvedEnglish.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !isResolving
    }

    private var sourceText: String {
        let source = translationDirection == .swedishToEnglish ? resolvedSwedish : resolvedEnglish
        return source.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var selectedImageOption: FlashcardArtworkStore.ArtworkOption? {
        guard imageOptions.indices.contains(selectedImageIndex) else { return nil }
        return imageOptions[selectedImageIndex]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Enter the Swedish word, English meaning, and pronunciation yourself. Translation lookup is optional.")
                            .font(.subheadline)
                            .foregroundStyle(CozyTheme.mutedCocoa)

                        TextField("Swedish word", text: $resolvedSwedish)
                            .focused($focusedField, equals: .swedish)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .customFlashcardFieldStyle()
                            .accessibilityLabel("Swedish word")

                        TextField("English meaning", text: $resolvedEnglish)
                            .focused($focusedField, equals: .english)
                            .textInputAutocapitalization(.sentences)
                            .customFlashcardFieldStyle()
                            .accessibilityLabel("English meaning")

                        TextField("Pronunciation (optional)", text: $pronunciation)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .customFlashcardFieldStyle()
                            .accessibilityLabel("Pronunciation")

                        Text("Translate \(translationDirection.sourceLanguage) → \(translationDirection.targetLanguage)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(CozyTheme.mutedCocoa)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Button {
                            Task { await resolveTranslation() }
                        } label: {
                            Label(isResolving ? "Translating…" : "Translate", systemImage: "arrow.left.arrow.right")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(sourceText.isEmpty || isResolving)

                        Button {
                            Task { await findImageOptions() }
                        } label: {
                            Label(isLoadingImageOptions ? "Finding images…" : "Preview images", systemImage: "photo")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(resolvedSwedish.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoadingImageOptions)

                        if let option = selectedImageOption {
                            VStack(spacing: 10) {
                                Image(uiImage: option.image)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(height: 180)
                                    .frame(maxWidth: .infinity)
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                HStack {
                                    Button {
                                        selectedImageIndex = (selectedImageIndex - 1 + imageOptions.count) % imageOptions.count
                                    } label: {
                                        Label("Previous", systemImage: "chevron.left")
                                    }
                                    .disabled(imageOptions.count < 2)

                                    Spacer()
                                    Text("\(selectedImageIndex + 1) of \(imageOptions.count)")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(CozyTheme.mutedCocoa)
                                    Spacer()

                                    Button {
                                        selectedImageIndex = (selectedImageIndex + 1) % imageOptions.count
                                    } label: {
                                        Label("Next", systemImage: "chevron.right")
                                            .labelStyle(.titleAndIcon)
                                    }
                                    .disabled(imageOptions.count < 2)
                                }
                                .font(.caption.weight(.semibold))
                                .tint(CozyTheme.forestMoss)
                            }
                            .padding(12)
                            .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        } else if !imageOptions.isEmpty {
                            Text("No image results found. You can still add this flashcard.")
                                .font(.footnote)
                                .foregroundStyle(CozyTheme.mutedCocoa)
                        }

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
            .onChange(of: focusedField) { _, field in
                switch field {
                case .swedish:
                    translationDirection = .swedishToEnglish
                case .english:
                    translationDirection = .englishToSwedish
                case nil:
                    break
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(CozyTheme.forestMoss)
                }
            }
        }
    }

    private func findImageOptions() async {
        let swedish = resolvedSwedish.trimmingCharacters(in: .whitespacesAndNewlines)
        let english = resolvedEnglish.trimmingCharacters(in: .whitespacesAndNewlines)
        let searchTerm = english.isEmpty ? swedish : english
        guard !searchTerm.isEmpty else { return }

        isLoadingImageOptions = true
        defer { isLoadingImageOptions = false }
        imageOptions = await FlashcardArtworkStore.searchAlternatives(for: searchTerm)
        selectedImageIndex = 0
        if imageOptions.isEmpty {
            saveError = "No image results found. You can still add the flashcard."
        } else {
            saveError = nil
        }
    }

    private func resolveTranslation() async {
        let query = sourceText
        guard !query.isEmpty else { return }
        isResolving = true
        saveError = nil
        defer { isResolving = false }

        do {
            let results = try await FolketsDictionaryStore.shared.search(query, limit: 60)
            if let match = dictionaryMatch(in: results, query: query) {
                applyTranslation(match.translation, swedish: match.swedish, pronunciation: match.pronunciation)
                return
            }
        } catch {
            // Continue to Apple Intelligence when the dictionary lookup is unavailable.
        }

        do {
            try await generateFallbackTranslation(for: query)
        } catch {
            saveError = error.localizedDescription
        }
    }

    private func dictionaryMatch(
        in results: [FolketsDictionaryEntry],
        query: String
    ) -> (swedish: String, translation: String, pronunciation: String)? {
        func normalize(_ value: String, locale: String) -> String {
            value.trimmingCharacters(in: .whitespacesAndNewlines)
                .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: locale))
        }

        if translationDirection == .swedishToEnglish {
            let normalized = normalize(query, locale: "sv_SE")
            guard let entry = results.first(where: { normalize($0.headword, locale: "sv_SE") == normalized }),
                  let english = entry.translations.first else { return nil }
            return (entry.headword, english, entry.pronunciation)
        }

        let normalized = normalize(query, locale: "en_US")
        guard let entry = results.first(where: {
            $0.translations.contains(where: { normalize($0, locale: "en_US") == normalized })
        }) else { return nil }
        return (entry.headword, query, entry.pronunciation)
    }

    private func applyTranslation(_ translated: String, swedish: String, pronunciation suggestedPronunciation: String? = nil) {
        resolvedSwedish = swedish
        resolvedEnglish = translated
        let fromSource = suggestedPronunciation?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        pronunciation = fromSource.isEmpty ? Self.englishFriendlyPronunciation(for: swedish) : fromSource
        saveError = nil
    }

    private func generateFallbackTranslation(for source: String) async throws {
        let from = translationDirection == .swedishToEnglish ? "sv" : "en"
        let to = translationDirection == .swedishToEnglish ? "en" : "sv"
        do {
            let translated = try await AppTranslationService.translate(source, from: from, to: to)
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            guard !translated.isEmpty else {
                saveError = "No translation could be generated. Try another word."
                return
            }
            if translationDirection == .swedishToEnglish {
                applyTranslation(translated, swedish: source)
            } else {
                applyTranslation(source, swedish: translated)
            }
        } catch {
            saveError = "Couldn’t translate that just now. Try again in a moment."
        }
    }

    private static func englishFriendlyPronunciation(for word: String) -> String {
        word.lowercased()
            .replacingOccurrences(of: "sj", with: "sh")
            .replacingOccurrences(of: "sk", with: "sk")
            .replacingOccurrences(of: "å", with: "aw")
            .replacingOccurrences(of: "ä", with: "eh")
            .replacingOccurrences(of: "ö", with: "er")
            .replacingOccurrences(of: "j", with: "y")
            .replacingOccurrences(of: "y", with: "ew")
    }

    private func saveFlashcard() {
        guard canSave else {
            saveError = "Enter both the Swedish word and English meaning before adding this flashcard."
            return
        }
        let newWord = SwedishWord(
            text: resolvedSwedish.trimmingCharacters(in: .whitespacesAndNewlines),
            translation: resolvedEnglish.trimmingCharacters(in: .whitespacesAndNewlines),
            phoneticGuide: pronunciation.trimmingCharacters(in: .whitespacesAndNewlines),
            audioFileName: "",
            lessonID: "custom",
            isBookmarked: true
        )
        modelContext.insert(newWord)
        if let selectedImageOption {
            FlashcardArtworkStore.save(selectedImageOption, for: newWord)
        }
        do {
            try modelContext.save()
            onAdd(newWord)
            dismiss()
        } catch {
            FlashcardArtworkStore.deleteArtwork(for: newWord)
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

private struct FlashcardCardShape: Shape {
    let isFullPicturePreview: Bool

    func path(in rect: CGRect) -> Path {
        if isFullPicturePreview {
            return RoundedRectangle(cornerRadius: 28, style: .continuous).path(in: rect)
        }

        return RoundedRectangle(cornerRadius: 28, style: .continuous)
            .path(in: rect)
    }
}

private struct FlashcardImageClipShape: InsettableShape {
    let isFullPreview: Bool
    private var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let insetRect = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let cornerRadius = max(0, 28 - insetAmount)

        return Path(
            roundedRect: insetRect,
            cornerRadius: cornerRadius,
            style: .continuous
        )
    }

    func inset(by amount: CGFloat) -> Self {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}

private struct FlashcardImageBorder: View {
    let isFullPreview: Bool

    var body: some View {
        FlashcardImageClipShape(isFullPreview: isFullPreview)
            .strokeBorder(CozyTheme.linenCream, lineWidth: 12)
    }
}

private struct FlashcardArtworkView: View {
    let word: SwedishWord
    var showsSourceLink = true
    @State private var artwork: UIImage?
    @State private var sourceURL: URL?
    @State private var imageURL: URL?
    @State private var isLoadingArtwork = false
    @State private var showingImageInfo = false

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottomLeading) {
                if let artwork {
                    Image(uiImage: artwork)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                } else {
                    ZStack {
                        CozyTheme.surface
                        Image(systemName: "photo")
                            .font(.system(size: 42, weight: .light, design: .default))
                            .foregroundStyle(CozyTheme.mutedCocoa.opacity(0.55))
                            .accessibilityLabel("No image available")
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }

                if isLoadingArtwork {
                    ProgressView()
                        .controlSize(.small)
                        .tint(CozyTheme.forestMoss)
                        .padding(9)
                        .background(.ultraThinMaterial, in: Circle())
                        .padding(12)
                        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topTrailing)
                        .accessibilityLabel("Loading flashcard image")
                }

                if showsSourceLink, sourceURL != nil || imageURL != nil {
                    Button {
                        showingImageInfo = true
                    } label: {
                        Label("Image information", systemImage: "info.circle")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(10)
                    .accessibilityLabel("Image source and sharing information")
                    .sheet(isPresented: $showingImageInfo) {
                        NavigationStack {
                            List {
                                Section("Image") {
                                    if let imageURL {
                                        Link("Open image", destination: imageURL)
                                    }
                                    if let sourceURL {
                                        Link("View source and license", destination: sourceURL)
                                    }
                                }
                                Section("Sharing guidelines") {
                                    Text("Check the image’s license and attribution requirements on its source page before sharing or reusing it.")
                                    if let guidelinesURL = URL(string: "https://commons.wikimedia.org/wiki/Commons:Reusing_content_outside_Wikimedia") {
                                        Link("Wikimedia Commons sharing guidelines", destination: guidelinesURL)
                                    }
                                }
                            }
                            .navigationTitle("Image information")
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar {
                                ToolbarItem(placement: .topBarTrailing) {
                                    Button("Done") { showingImageInfo = false }
                                }
                            }
                        }
                        .presentationDetents([.medium, .large])
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .frame(maxWidth: .infinity)
        .task(id: word.id) {
            guard word.lessonID == "custom" || word.lessonID == "dictionary" else {
                isLoadingArtwork = false
                return
            }

            isLoadingArtwork = true
            let result = await FlashcardArtworkStore.loadOrFetch(for: word)
            artwork = result.image
            sourceURL = result.sourceURL
            imageURL = result.imageURL
            isLoadingArtwork = false
        }
    }
}


@MainActor
enum FlashcardArtworkStore {
    struct Result {
        let image: UIImage?
        let sourceURL: URL?
        let imageURL: URL?
    }

    struct ArtworkOption: Identifiable {
        let id: String
        let image: UIImage
        let sourceURL: URL
        let imageURL: URL?
    }

    private static let imageCache = NSCache<NSString, UIImage>()

    private struct SearchResponse: Decodable {
        struct Query: Decodable {
            struct Page: Decodable {
                struct ImageInfo: Decodable {
                    let thumburl: URL?
                    let url: URL?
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

    static func preload(for words: [SwedishWord]) async {
        for startIndex in stride(from: 0, to: words.count, by: 2) {
            let batch = words.dropFirst(startIndex).prefix(2)
            let tasks = batch.map { word in
                Task { await loadOrFetch(for: word) }
            }
            for task in tasks {
                _ = await task.value
            }
        }
    }

    static func deleteArtwork(for word: SwedishWord) {
        imageCache.removeObject(forKey: word.id.uuidString as NSString)
        let imageFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).image")
        let sourceFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).source")
        let imageURLFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).imageURL")
        try? FileManager.default.removeItem(at: imageFile)
        try? FileManager.default.removeItem(at: sourceFile)
        try? FileManager.default.removeItem(at: imageURLFile)
    }

    static func save(_ option: ArtworkOption, for word: SwedishWord) {
        do {
            try FileManager.default.createDirectory(at: artworkDirectory, withIntermediateDirectories: true)
            guard let data = option.image.jpegData(compressionQuality: 0.88) else { return }
            try data.write(to: artworkDirectory.appendingPathComponent("\(word.id.uuidString).image"), options: .atomic)
            try option.sourceURL.absoluteString.write(
                to: artworkDirectory.appendingPathComponent("\(word.id.uuidString).source"),
                atomically: true,
                encoding: .utf8
            )
            if let imageURL = option.imageURL {
                try imageURL.absoluteString.write(
                    to: artworkDirectory.appendingPathComponent("\(word.id.uuidString).imageURL"),
                    atomically: true,
                    encoding: .utf8
                )
            }
            imageCache.setObject(option.image, forKey: word.id.uuidString as NSString)
        } catch {
            // Artwork is optional; the flashcard itself can still be saved.
        }
    }

    static func searchAlternatives(for searchTerm: String) async -> [ArtworkOption] {
        guard var components = URLComponents(string: "https://api.openverse.engineering/v1/images/") else { return [] }
        components.queryItems = [
            URLQueryItem(name: "q", value: searchTerm),
            URLQueryItem(name: "page_size", value: "8"),
            URLQueryItem(name: "license", value: "cc0,pdm,by,by-sa"),
            URLQueryItem(name: "mature", value: "false")
        ]
        guard let apiURL = components.url else { return [] }

        do {
            var request = URLRequest(url: apiURL)
            request.setValue("SwedishLanguageApp/1.0 (flashcard images)", forHTTPHeaderField: "User-Agent")
            let (responseData, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }

            guard let json = try? JSONSerialization.jsonObject(with: responseData) as? [String: Any],
                  let results = json["results"] as? [[String: Any]] else { return [] }

            var options: [ArtworkOption] = []
            for result in results {
                guard let thumbnailURLString = result["thumbnail"] as? String,
                      let thumbnailURL = URL(string: thumbnailURLString),
                      let sourceURLString = result["foreign_landing_url"] as? String,
                      let sourceURL = URL(string: sourceURLString) else { continue }
                let (imageData, imageResponse) = try await URLSession.shared.data(from: thumbnailURL)
                guard (imageResponse as? HTTPURLResponse)?.statusCode == 200,
                      imageData.count <= 5_000_000,
                      let image = UIImage(data: imageData) else { continue }
                options.append(ArtworkOption(
                    id: sourceURL.absoluteString,
                    image: image,
                    sourceURL: sourceURL,
                    imageURL: (result["url"] as? String).flatMap(URL.init(string:))
                ))
                if options.count == 6 { break }
            }
            return options
        } catch {
            return []
        }
    }

    static func loadOrFetch(for word: SwedishWord) async -> Result {
        let cacheKey = word.id.uuidString as NSString
        if let image = imageCache.object(forKey: cacheKey) {
            let sourceFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).source")
            let imageURLFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).imageURL")
            let source = try? String(contentsOf: sourceFile, encoding: .utf8)
            let imageURL = try? String(contentsOf: imageURLFile, encoding: .utf8)
            return Result(
                image: image,
                sourceURL: source.flatMap(URL.init(string:)),
                imageURL: imageURL.flatMap(URL.init(string:))
            )
        }

        let imageFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).image")
        let sourceFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).source")
        if let data = try? Data(contentsOf: imageFile), let image = UIImage(data: data) {
            imageCache.setObject(image, forKey: cacheKey)
            let imageURLFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).imageURL")
            let source = try? String(contentsOf: sourceFile, encoding: .utf8)
            let imageURL = try? String(contentsOf: imageURLFile, encoding: .utf8)
            return Result(
                image: image,
                sourceURL: source.flatMap(URL.init(string:)),
                imageURL: imageURL.flatMap(URL.init(string:))
            )
        }

        let englishTranslation = word.translation.trimmingCharacters(in: .whitespacesAndNewlines)
        let swedishWord = word.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseTerm = englishTranslation.isEmpty ? swedishWord : englishTranslation

        guard !baseTerm.isEmpty,
              var components = URLComponents(string: "https://api.openverse.engineering/v1/images/") else {
            return Result(image: nil, sourceURL: nil, imageURL: nil)
        }
        components.queryItems = [
            URLQueryItem(name: "q", value: baseTerm),
            URLQueryItem(name: "page_size", value: "1"),
            URLQueryItem(name: "license", value: "cc0,pdm,by,by-sa"),
            URLQueryItem(name: "mature", value: "false")
        ]
        guard let apiURL = components.url else { return Result(image: nil, sourceURL: nil, imageURL: nil) }

        do {
            var request = URLRequest(url: apiURL)
            request.setValue("SwedishLanguageApp/1.0 (flashcard images)", forHTTPHeaderField: "User-Agent")
            let (responseData, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                return Result(image: nil, sourceURL: nil, imageURL: nil)
            }

            // Parse Openverse response
            guard let json = try? JSONSerialization.jsonObject(with: responseData) as? [String: Any],
                  let results = json["results"] as? [[String: Any]],
                  let firstResult = results.first,
                  let thumbnailURLString = firstResult["thumbnail"] as? String,
                  let thumbnailURL = URL(string: thumbnailURLString),
                  let sourceURLString = firstResult["foreign_landing_url"] as? String,
                  let sourceURL = URL(string: sourceURLString) else {
                return Result(image: nil, sourceURL: nil, imageURL: nil)
            }

            let (imageData, imageResponse) = try await URLSession.shared.data(from: thumbnailURL)
            guard
                (imageResponse as? HTTPURLResponse)?.statusCode == 200,
                imageData.count <= 5_000_000,
                !Task.isCancelled,
                let image = UIImage(data: imageData)
            else {
                return Result(image: nil, sourceURL: nil, imageURL: nil)
            }

            let imageURL = (firstResult["url"] as? String).flatMap(URL.init(string:))

            try FileManager.default.createDirectory(at: artworkDirectory, withIntermediateDirectories: true)
            try imageData.write(to: imageFile, options: .atomic)
            try sourceURL.absoluteString.write(to: sourceFile, atomically: true, encoding: .utf8)
            if let imageURL {
                let imageURLFile = artworkDirectory.appendingPathComponent("\(word.id.uuidString).imageURL")
                try imageURL.absoluteString.write(to: imageURLFile, atomically: true, encoding: .utf8)
            }
            imageCache.setObject(image, forKey: cacheKey)
            return Result(image: image, sourceURL: sourceURL, imageURL: imageURL)
        } catch {
            return Result(image: nil, sourceURL: nil, imageURL: nil)
        }
    }
}

#Preview {
    MainTabView()
        .modelContainer(for: [SwedishWord.self, UserStats.self, StudyTheme.self], inMemory: true)
}

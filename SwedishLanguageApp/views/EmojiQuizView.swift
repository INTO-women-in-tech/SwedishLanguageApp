import SwiftUI
import UIKit

// MARK: - QUESTIONS

struct EmojiQuizSeed: Sendable {
    let swedish: String
    let english: String
}

struct EmojiQuizQuestion: Identifiable, Sendable {
    let id = UUID()
    let emoji: String
    let answer: String
    let english: String
    let options: [String]
}

enum EmojiQuizBuilder {
    static func makeQuestions(from seeds: [EmojiQuizSeed], count: Int = 10) async -> [EmojiQuizQuestion] {
        await Task.detached(priority: .userInitiated) {
            build(seeds: seeds, count: count)
        }.value
    }

    private static func build(seeds: [EmojiQuizSeed], count: Int) -> [EmojiQuizQuestion] {
        let catalog = EmojiWordCatalog.shared
        var chosen: [EmojiWordEntry] = []
        var usedEmojis = Set<String>()
        var usedAnswers = Set<String>()

        func accept(_ entry: EmojiWordEntry, answer: String? = nil, english: String? = nil) {
            let emojiKey = EmojiWordCatalog.normalizedEmoji(entry.emoji)
            guard usedEmojis.insert(emojiKey).inserted else { return }
            let finalAnswer = EmojiWordCatalog.displayForm(answer ?? entry.swedish)
            guard !finalAnswer.isEmpty else { return }
            let answerKey = EmojiWordCatalog.normalized(finalAnswer)
            guard usedAnswers.insert(answerKey).inserted else { return }
            chosen.append(
                EmojiWordEntry(
                    emoji: entry.emoji,
                    swedish: finalAnswer,
                    english: english ?? entry.english,
                    exactAliases: entry.exactAliases,
                    keywords: entry.keywords,
                    isCurated: entry.isCurated
                )
            )
        }

        // The learner's own words get first pick.
        let personalized = seeds.shuffled()
        let personalizedTarget = min(count, 5)
        for seed in personalized where chosen.count < personalizedTarget {
            guard let entry = catalog.entry(forSwedish: seed.swedish, english: seed.english) else { continue }
            accept(entry, answer: seed.swedish, english: seed.english)
        }

        // Keep a few familiar curated words, then let the wider emoji universe fill the rest.
        let curatedTarget = min(count, max(chosen.count + 2, 5))
        for entry in catalog.curated.shuffled() where chosen.count < curatedTarget {
            accept(entry)
        }
        for entry in catalog.quizEntries.filter({ !$0.isCurated }).shuffled() where chosen.count < count {
            accept(entry)
        }
        for entry in catalog.quizEntries.shuffled() where chosen.count < count {
            accept(entry)
        }

        guard chosen.count >= 4 else { return [] }

        let questions = chosen.shuffled().prefix(count).map { entry in
            EmojiQuizQuestion(
                emoji: entry.emoji,
                answer: entry.swedish,
                english: entry.english,
                options: options(for: entry, pool: catalog.optionPool)
            )
        }
        return Array(questions)
    }

    private static func options(for entry: EmojiWordEntry, pool: [String]) -> [String] {
        let correctKey = EmojiWordCatalog.normalized(entry.swedish)
        let correctTokens = Set(correctKey.split(whereSeparator: \.isWhitespace))
        var options = [entry.swedish]
        var optionKeys = Set([correctKey])

        for candidate in pool.shuffled() {
            let key = EmojiWordCatalog.normalized(candidate)
            guard !key.isEmpty, !optionKeys.contains(key) else { continue }
            guard !key.contains(correctKey), !correctKey.contains(key) else { continue }
            let tokens = Set(key.split(whereSeparator: \.isWhitespace))
            guard tokens.isDisjoint(with: correctTokens) else { continue }
            options.append(candidate)
            optionKeys.insert(key)
            if options.count == 4 { break }
        }

        // Extremely small catalogues still need four choices.
        if options.count < 4 {
            for candidate in pool where options.count < 4 {
                let key = EmojiWordCatalog.normalized(candidate)
                guard !key.isEmpty, !optionKeys.contains(key) else { continue }
                options.append(candidate)
                optionKeys.insert(key)
            }
        }

        return options.shuffled()
    }
}

// MARK: - HAPTICS

@MainActor
private enum EmojiQuizHaptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let notification = UINotificationFeedbackGenerator()

    static func prepare() {
        light.prepare()
        medium.prepare()
        notification.prepare()
    }

    static func selection() {
        light.impactOccurred()
    }

    static func success() {
        notification.notificationOccurred(.success)
    }

    static func error() {
        notification.notificationOccurred(.error)
    }

    static func streak() {
        medium.impactOccurred()
    }

    static func finish(ratio: Double) {
        if ratio >= 0.6 {
            notification.notificationOccurred(.success)
        } else {
            notification.notificationOccurred(.warning)
        }
    }
}

// MARK: - QUIZ VIEW

struct EmojiQuizView: View {
    let words: [SwedishWord]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("emojiQuiz.bestStreak") private var bestStreak = 0

    @State private var questions: [EmojiQuizQuestion] = []
    @State private var currentIndex = 0
    @State private var score = 0
    @State private var streak = 0
    @State private var selectedAnswer: String?
    @State private var missedQuestions: [EmojiQuizQuestion] = []
    @State private var isFinished = false
    @State private var isLoading = true
    @State private var loadTask: Task<Void, Never>?
    @State private var feedbackTask: Task<Void, Never>?
    @State private var cardFloating = false
    @State private var burstToken = UUID()

    private var currentQuestion: EmojiQuizQuestion? {
        guard questions.indices.contains(currentIndex) else { return nil }
        return questions[currentIndex]
    }

    private var progress: Double {
        guard !questions.isEmpty else { return 0 }
        let answered = currentIndex + (selectedAnswer == nil ? 0 : 1)
        return min(1, Double(answered) / Double(questions.count))
    }

    private var accuracy: Double {
        guard !questions.isEmpty else { return 0 }
        return Double(score) / Double(questions.count)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header

                        if isLoading {
                            loadingCard
                        } else if isFinished {
                            EmojiQuizSummaryCard(
                                score: score,
                                total: questions.count,
                                bestStreak: bestStreak,
                                missedQuestions: missedQuestions,
                                onRestart: restart,
                                onDone: { dismiss() }
                            )
                        } else if let question = currentQuestion {
                            gameContent(question)
                                .id(question.id)
                                .transition(
                                    .asymmetric(
                                        insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .move(edge: .leading).combined(with: .opacity)
                                    )
                                )
                        } else {
                            emptyCard
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                }
                .scrollIndicators(.hidden)
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear {
            EmojiQuizHaptics.prepare()
            startIfNeeded()
        }
        .onDisappear {
            loadTask?.cancel()
            feedbackTask?.cancel()
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 8) {
                        Text("ORDSPEL")
                            .font(.caption2.bold())
                            .tracking(1.5)
                            .foregroundStyle(CozyTheme.warmTerracotta)

                        Text("Gissa ordet")
                            .font(.system(size: 10, weight: .bold, design: .default))
                            .foregroundStyle(CozyTheme.linenCream)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(CozyTheme.forestMoss, in: Capsule())
                    }

                    Text("Emoji Quiz")
                        .font(.system(size: 29, weight: .bold, design: .default))
                        .foregroundStyle(CozyTheme.espressoBrown)

                    Text("Match the emoji to the Swedish word.")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }

                Spacer(minLength: 0)

                Button {
                    EmojiQuizHaptics.selection()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold, design: .default))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .frame(width: 34, height: 34)
                        .background(CozyTheme.linenCream.opacity(0.92), in: Circle())
                        .overlay(Circle().strokeBorder(CozyTheme.surfaceOutline))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close emoji quiz")
            }

            if !isFinished, !questions.isEmpty {
                HStack(spacing: 8) {
                    Label("\(min(currentIndex + 1, questions.count)) av \(questions.count)", systemImage: "square.stack.3d.up.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CozyTheme.mutedCocoa)

                    Spacer(minLength: 0)

                    quizStatChip(
                        "\(score)",
                        symbol: "star.fill",
                        color: CozyTheme.honeyAmber
                    )

                    if streak > 1 {
                        quizStatChip(
                            "\(streak)",
                            symbol: "flame.fill",
                            color: CozyTheme.warmTerracotta
                        )
                        .transition(.scale.combined(with: .opacity))
                    }
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(CozyTheme.toastedAlmond.opacity(0.42))

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [CozyTheme.softOlive, CozyTheme.forestMoss],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(10, proxy.size.width * progress))
                            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: progress)
                    }
                }
                .frame(height: 8)
                .accessibilityLabel("Quiz progress")
                .accessibilityValue("\(currentIndex) of \(questions.count) answered")
            }
        }
    }

    private func quizStatChip(_ text: String, symbol: String, color: Color) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(CozyTheme.linenCream, in: Capsule())
            .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline))
            .contentTransition(.numericText())
            .animation(.spring(response: 0.3, dampingFraction: 0.65), value: text)
    }

    // MARK: Game

    private func gameContent(_ question: EmojiQuizQuestion) -> some View {
        VStack(spacing: 16) {
            emojiCard(question)

            if let selectedAnswer {
                feedbackCard(question, isCorrect: selectedAnswer == question.answer)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                Text("Vilket svenskt ord passar?")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
            }

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ],
                spacing: 12
            ) {
                ForEach(question.options.indices, id: \.self) { index in
                    optionButton(question.options[index], index: index, question: question)
                }
            }
        }
    }

    private func emojiCard(_ question: EmojiQuizQuestion) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            CozyTheme.linenCream,
                            CozyTheme.honeyAmber.opacity(0.26),
                            CozyTheme.mutedClay.opacity(0.20)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(CozyTheme.honeyAmber.opacity(0.18))
                .frame(width: 160, height: 160)
                .blur(radius: 4)
                .offset(x: -112, y: -54)

            Circle()
                .fill(CozyTheme.softOlive.opacity(0.16))
                .frame(width: 140, height: 140)
                .blur(radius: 5)
                .offset(x: 116, y: 62)

            Text(question.emoji)
                .font(.system(size: 108, design: .default))
                .offset(y: reduceMotion ? 0 : (cardFloating ? -5 : 5))
                .scaleEffect(selectedAnswer == nil ? 1 : (selectedAnswer == question.answer ? 1.03 : 0.97))
                .animation(.spring(response: 0.5, dampingFraction: 0.62), value: selectedAnswer)
                .shadow(color: CozyTheme.espressoBrown.opacity(0.16), radius: 12, x: 0, y: 9)
                .accessibilityLabel("Emoji clue")

            if selectedAnswer == question.answer {
                SparkleBurst()
                    .id(burstToken)
            }
        }
        .frame(height: 208)
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
        .shadow(color: CozyTheme.espressoBrown.opacity(0.09), radius: 16, x: 0, y: 8)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true)) {
                cardFloating = true
            }
        }
    }

    private func feedbackCard(_ question: EmojiQuizQuestion, isCorrect: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isCorrect ? "checkmark.seal.fill" : "lightbulb.fill")
                .font(.system(size: 22, weight: .semibold, design: .default))
                .foregroundStyle(isCorrect ? CozyTheme.forestMoss : CozyTheme.warmTerracotta)
                .symbolEffect(.bounce, value: selectedAnswer)

            VStack(alignment: .leading, spacing: 3) {
                Text(isCorrect ? "Rätt!" : "Nästan!")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(CozyTheme.espressoBrown)

                Text("\(question.answer) · \(question.english)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }

            Spacer(minLength: 0)

            Button {
                EmojiQuizHaptics.selection()
                advance()
            } label: {
                Text(currentIndex >= questions.count - 1 ? "Resultat" : "Nästa")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(CozyTheme.linenCream)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        (isCorrect ? CozyTheme.forestMoss : CozyTheme.warmTerracotta),
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(
            (isCorrect ? CozyTheme.forestMoss : CozyTheme.warmTerracotta).opacity(0.10),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    (isCorrect ? CozyTheme.forestMoss : CozyTheme.warmTerracotta).opacity(0.24)
                )
        )
    }

    private func optionButton(_ option: String, index: Int, question: EmojiQuizQuestion) -> some View {
        let hasAnswered = selectedAnswer != nil
        let isCorrect = option == question.answer
        let isSelected = option == selectedAnswer
        let showCorrect = hasAnswered && isCorrect
        let showWrong = hasAnswered && isSelected && !isCorrect

        return Button {
            guard !hasAnswered else { return }
            choose(option, for: question)
        } label: {
            HStack(spacing: 9) {
                Text(optionLetter(index))
                    .font(.system(size: 10, weight: .bold, design: .default))
                    .foregroundStyle(letterColor(showCorrect: showCorrect, showWrong: showWrong, dimmed: hasAnswered && !showCorrect && !showWrong))
                    .frame(width: 23, height: 23)
                    .background(
                        Circle()
                            .fill(letterBackground(showCorrect: showCorrect, showWrong: showWrong, dimmed: hasAnswered && !showCorrect && !showWrong))
                    )

                Text(option)
                    .font(.system(.body, design: .default).weight(.semibold))
                    .foregroundStyle(optionForeground(showCorrect: showCorrect, showWrong: showWrong, dimmed: hasAnswered && !showCorrect && !showWrong))
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if showCorrect || showWrong {
                    Image(systemName: showCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(.system(size: 17, weight: .bold, design: .default))
                        .foregroundStyle(CozyTheme.linenCream)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(optionBackground(showCorrect: showCorrect, showWrong: showWrong))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(optionBorder(showCorrect: showCorrect, showWrong: showWrong))
            )
            .shadow(
                color: showCorrect ? CozyTheme.forestMoss.opacity(0.18) : .clear,
                radius: 10,
                x: 0,
                y: 4
            )
            .opacity(hasAnswered && !showCorrect && !showWrong ? 0.62 : 1)
            .animation(.spring(response: 0.35, dampingFraction: 0.7), value: selectedAnswer)
        }
        .buttonStyle(CozyAnswerButtonStyle())
        .disabled(hasAnswered)
        .accessibilityLabel(option)
        .accessibilityHint(hasAnswered ? "" : "Choose this answer")
    }

    private func optionLetter(_ index: Int) -> String {
        let letters = ["A", "B", "C", "D", "E", "F"]
        return letters.indices.contains(index) ? letters[index] : "•"
    }

    private func letterColor(showCorrect: Bool, showWrong: Bool, dimmed: Bool) -> Color {
        if showCorrect || showWrong { return CozyTheme.linenCream }
        return dimmed ? CozyTheme.mutedCocoa.opacity(0.6) : CozyTheme.mutedCocoa
    }

    private func letterBackground(showCorrect: Bool, showWrong: Bool, dimmed: Bool) -> Color {
        if showCorrect { return CozyTheme.forestMoss }
        if showWrong { return CozyTheme.warmTerracotta }
        return dimmed ? CozyTheme.toastedAlmond.opacity(0.3) : CozyTheme.toastedAlmond.opacity(0.45)
    }

    private func optionForeground(showCorrect: Bool, showWrong: Bool, dimmed: Bool) -> Color {
        if showCorrect || showWrong { return CozyTheme.linenCream }
        return dimmed ? CozyTheme.mutedCocoa : CozyTheme.espressoBrown
    }

    private func optionBackground(showCorrect: Bool, showWrong: Bool) -> some ShapeStyle {
        if showCorrect { return AnyShapeStyle(CozyTheme.forestMoss) }
        if showWrong { return AnyShapeStyle(CozyTheme.warmTerracotta) }
        return AnyShapeStyle(CozyTheme.linenCream)
    }

    private func optionBorder(showCorrect: Bool, showWrong: Bool) -> Color {
        if showCorrect { return CozyTheme.forestMoss }
        if showWrong { return CozyTheme.warmTerracotta }
        return CozyTheme.surfaceOutline
    }

    // MARK: Loading and empty states

    private var loadingCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(CozyTheme.honeyAmber.opacity(0.20))
                    .frame(width: 74, height: 74)
                Text("🎲")
                    .font(.system(size: 38, design: .default))
                    .phaseAnimator([false, true]) { content, phase in
                        content.rotationEffect(.degrees(phase ? 8 : -8))
                    } animation: { _ in
                        .easeInOut(duration: 0.9)
                    }
            }

            Text("Plockar fram emojis…")
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)

            Text("Matchar dem med svenska ord.")
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
        }
        .frame(maxWidth: .infinity)
        .padding(30)
        .background(CozyTheme.surface.opacity(0.75), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
    }

    private var emptyCard: some View {
        VStack(spacing: 12) {
            Text("🫥")
                .font(.system(size: 58, design: .default))
                .phaseAnimator([false, true]) { content, phase in
                    content.scaleEffect(phase ? 1.06 : 0.96)
                } animation: { _ in
                    .easeInOut(duration: 1.6)
                }

            Text("Inga emojiord än")
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)

            Text("Add a few words to your lessons and the quiz will start using them.")
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
                .multilineTextAlignment(.center)

            Button {
                EmojiQuizHaptics.selection()
                restart()
            } label: {
                Label("Försök igen", systemImage: "arrow.clockwise")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CozyTheme.forestMoss)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(CozyTheme.linenCream, in: Capsule())
                    .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
    }

    // MARK: Logic

    private func startIfNeeded() {
        guard questions.isEmpty, !isFinished, loadTask == nil else { return }
        let seeds = words.map { EmojiQuizSeed(swedish: $0.text, english: $0.translation) }
        isLoading = true

        loadTask = Task {
            let generated = await EmojiQuizBuilder.makeQuestions(from: seeds)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
                    questions = generated
                    isLoading = false
                    loadTask = nil
                }
            }
        }
    }

    private func choose(_ option: String, for question: EmojiQuizQuestion) {
        guard selectedAnswer == nil else { return }
        let isCorrect = option == question.answer

        withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
            selectedAnswer = option
        }

        EmojiQuizHaptics.selection()

        if isCorrect {
            score += 1
            streak += 1
            bestStreak = max(bestStreak, streak)
            burstToken = UUID()
            EmojiQuizHaptics.success()
            if [3, 5, 10].contains(streak) {
                EmojiQuizHaptics.streak()
            }
        } else {
            streak = 0
            EmojiQuizHaptics.error()
            if !missedQuestions.contains(where: { $0.answer == question.answer }) {
                missedQuestions.append(question)
            }
        }

        feedbackTask?.cancel()
        let delay: Duration = isCorrect ? .milliseconds(1_900) : .milliseconds(2_900)
        feedbackTask = Task {
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await MainActor.run { advance() }
        }
    }

    private func advance() {
        guard !questions.isEmpty, currentIndex < questions.count, selectedAnswer != nil else { return }
        feedbackTask?.cancel()
        feedbackTask = nil

        if currentIndex >= questions.count - 1 {
            EmojiQuizHaptics.finish(ratio: accuracy)
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) {
                isFinished = true
                selectedAnswer = nil
            }
        } else {
            EmojiQuizHaptics.selection()
            withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
                currentIndex += 1
                selectedAnswer = nil
            }
        }
    }

    private func restart() {
        feedbackTask?.cancel()
        feedbackTask = nil
        loadTask?.cancel()
        loadTask = nil

        withAnimation(.spring(response: 0.45, dampingFraction: 0.9)) {
            questions = []
            currentIndex = 0
            score = 0
            streak = 0
            selectedAnswer = nil
            missedQuestions = []
            isFinished = false
            isLoading = true
        }

        startIfNeeded()
    }
}

// MARK: - OPTION BUTTON STYLE

private struct CozyAnswerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.58), value: configuration.isPressed)
    }
}

// MARK: - SPARKLE BURST

private struct SparkleBurst: View {
    private let particleCount = 11

    var body: some View {
        ZStack {
            ForEach(0..<particleCount, id: \.self) { index in
                SparkleParticle(index: index, total: particleCount)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SparkleParticle: View {
    let index: Int
    let total: Int

    @State private var progress: CGFloat = 0

    var body: some View {
        let angle = Double(index) / Double(total) * 2 * .pi
        let distance = CGFloat(72 + (index % 3) * 22)
        let symbol = index.isMultiple(of: 3) ? "star.fill" : "sparkle"

        return Image(systemName: symbol)
            .font(.system(size: index.isMultiple(of: 2) ? 15 : 10, weight: .bold, design: .default))
            .foregroundStyle(index.isMultiple(of: 2) ? CozyTheme.honeyAmber : CozyTheme.softOlive)
            .offset(
                x: CGFloat(cos(angle)) * distance * progress,
                y: CGFloat(sin(angle)) * distance * progress
            )
            .opacity(Double(1 - progress))
            .scaleEffect(1 - progress * 0.35)
            .onAppear {
                withAnimation(.easeOut(duration: 0.78)) {
                    progress = 1
                }
            }
    }
}

// MARK: - SUMMARY

private struct EmojiQuizSummaryCard: View {
    let score: Int
    let total: Int
    let bestStreak: Int
    let missedQuestions: [EmojiQuizQuestion]
    let onRestart: () -> Void
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ringProgress: Double = 0
    @State private var heroScale: CGFloat = 0.7

    private var ratio: Double {
        guard total > 0 else { return 0 }
        return Double(score) / Double(total)
    }

    private var heroEmoji: String {
        if total == 0 { return "🌱" }
        if score == total { return "🏆" }
        if ratio >= 0.7 { return "🎉" }
        if ratio >= 0.4 { return "🌿" }
        return "🌱"
    }

    private var title: String {
        if total == 0 { return "Inga ord den här gången" }
        if score == total { return "Perfekt!" }
        if ratio >= 0.7 { return "Snyggt jobbat!" }
        if ratio >= 0.4 { return "Bra kämpat!" }
        return "Fortsätt öva!"
    }

    private var message: String {
        if total == 0 { return "Add a few words and try again." }
        if score == total { return "Du är en stjärna. Alla rätt!" }
        if ratio >= 0.7 { return "Du börjar få grepp om orden." }
        if ratio >= 0.4 { return "Några fler rundor och du har dem." }
        return "Varje gissning lär dig något nytt."
    }

    var body: some View {
        VStack(spacing: 20) {
            ZStack {
                Circle()
                    .stroke(CozyTheme.toastedAlmond.opacity(0.38), lineWidth: 13)

                Circle()
                    .trim(from: 0, to: ringProgress)
                    .stroke(
                        AngularGradient(
                            colors: [
                                CozyTheme.softOlive,
                                CozyTheme.forestMoss,
                                CozyTheme.honeyAmber,
                                CozyTheme.softOlive
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 13, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: CozyTheme.forestMoss.opacity(0.22), radius: 6, x: 0, y: 3)

                VStack(spacing: 2) {
                    Text(heroEmoji)
                        .font(.system(size: 48, design: .default))
                        .scaleEffect(heroScale)

                    Text("\(score) / \(total)")
                        .font(.system(size: 25, weight: .bold, design: .default))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .contentTransition(.numericText())
                }
            }
            .frame(width: 168, height: 168)
            .padding(.top, 4)

            VStack(spacing: 5) {
                Text(title)
                    .font(.system(size: 26, weight: .bold, design: .default))
                    .foregroundStyle(CozyTheme.espressoBrown)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 10) {
                summaryChip(
                    "\(Int((ratio * 100).rounded()))% rätt",
                    symbol: "checkmark.circle.fill",
                    color: CozyTheme.forestMoss
                )
                summaryChip(
                    "Bästa svit \(bestStreak)",
                    symbol: "flame.fill",
                    color: CozyTheme.warmTerracotta
                )
            }

            if !missedQuestions.isEmpty {
                VStack(alignment: .leading, spacing: 9) {
                    Text("ATT ÖVA PÅ")
                        .font(.caption2.bold())
                        .tracking(1.2)
                        .foregroundStyle(CozyTheme.warmTerracotta)

                    ForEach(missedQuestions) { question in
                        HStack(spacing: 11) {
                            Text(question.emoji)
                                .font(.system(size: 27, design: .default))
                                .frame(width: 44, height: 44)
                                .background(
                                    CozyTheme.honeyAmber.opacity(0.18),
                                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(question.answer)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(CozyTheme.espressoBrown)
                                Text(question.english)
                                    .font(.caption)
                                    .foregroundStyle(CozyTheme.mutedCocoa)
                            }

                            Spacer(minLength: 0)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(spacing: 10) {
                Button {
                    EmojiQuizHaptics.selection()
                    onRestart()
                } label: {
                    Label("Spela igen", systemImage: "arrow.clockwise")
                        .font(.headline)
                        .foregroundStyle(CozyTheme.linenCream)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(
                            LinearGradient(
                                colors: [CozyTheme.forestMoss, CozyTheme.softOlive],
                                startPoint: .leading,
                                endPoint: .trailing
                            ),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                }
                .buttonStyle(.plain)

                Button {
                    EmojiQuizHaptics.selection()
                    onDone()
                } label: {
                    Text("Klar")
                        .font(.headline)
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(CozyTheme.surfaceOutline)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .background(CozyTheme.surface.opacity(0.78), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(CozyTheme.surfaceOutline)
        )
        .shadow(color: CozyTheme.espressoBrown.opacity(0.07), radius: 16, x: 0, y: 8)
        .onAppear {
            guard !reduceMotion else {
                ringProgress = ratio
                heroScale = 1
                return
            }
            withAnimation(.easeOut(duration: 0.95).delay(0.12)) {
                ringProgress = ratio
            }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.58).delay(0.18)) {
                heroScale = 1
            }
        }
    }

    private func summaryChip(_ text: String, symbol: String, color: Color) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.bold))
            .foregroundStyle(color)
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(CozyTheme.linenCream, in: Capsule())
            .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline))
    }
}

// MARK: - LEARN PAGE CARD

struct EmojiQuizLaunchCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Text("🕵️")
                    .font(.system(size: 32, design: .default))
                    .frame(width: 54, height: 54)
                    .background(
                        LinearGradient(
                            colors: [
                                CozyTheme.honeyAmber.opacity(0.30),
                                CozyTheme.mutedClay.opacity(0.24)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        Text("Emoji Quiz")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(CozyTheme.espressoBrown)
                        Text("NY")
                            .font(.system(size: 9, weight: .bold, design: .default))
                            .tracking(0.6)
                            .foregroundStyle(CozyTheme.linenCream)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(CozyTheme.warmTerracotta, in: Capsule())
                    }
                    Text("Matcha emojin med ett svenskt ord.")
                        .font(.caption)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold, design: .default))
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 19, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .strokeBorder(CozyTheme.surfaceOutline)
            )
            .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open Emoji Quiz")
        .accessibilityHint("Guess Swedish words from emoji clues")
    }
}

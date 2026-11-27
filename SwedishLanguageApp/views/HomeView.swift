import SwiftUI
import FoundationModels

private enum TranslationDirection: String, CaseIterable, Identifiable {
    case englishToSwedish = "English → Swedish"
    case swedishToEnglish = "Swedish → English"

    var id: String { rawValue }
    var instruction: String {
        switch self {
        case .englishToSwedish: "Translate the English input into natural Swedish."
        case .swedishToEnglish: "Translate the Swedish input into natural English."
        }
    }

    var speechLanguage: String {
        switch self {
        case .englishToSwedish: "sv"
        case .swedishToEnglish: "en"
        }
    }
}

struct HomeView: View {
    @State private var translationDirection = TranslationDirection.englishToSwedish
    @State private var translationInput = ""
    @State private var translationResult = ""
    @State private var isTranslating = false
    @State private var translatorSession: LanguageModelSession?
    @State private var translationError = ""
    @FocusState private var isTranslationFocused: Bool
    private let phrases = [
        ("Vad mysigt!", "How cozy!"),
        ("Vi tar en fika.", "Let’s have a coffee break."),
        ("Det löser sig.", "It’ll work out."),
        ("Ingen fara.", "No worries."),
        ("Vilken härlig dag.", "What a lovely day.")
    ]
    private var dailyIndex: Int {
        (Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 1) % phrases.count
    }
    private var phraseOfTheDay: (String, String) { phrases[dailyIndex] }
    private let swedishFacts = [
        ("Fika is a social ritual", "A fika is more than coffee. It’s a little pause to share something warm and sweet with other people."),
        ("Midsummer is a big deal", "Many Swedes celebrate around the summer solstice with flowers, music, dancing, and plenty of strawberries."),
        ("Allemansrätten means access to nature", "The right of public access lets people enjoy much of Sweden’s countryside, with a responsibility to respect nature and landowners."),
        ("Lagom is about balance", "Lagom is often used for something that feels just right: not too much and not too little.")
    ]
    private var factOfTheDay: (String, String) { swedishFacts[dailyIndex % swedishFacts.count] }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                VStack(alignment: .leading, spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            translatorCard
                            phraseCard
                            factCard
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 14)
                        .padding(.bottom, 24)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                }
                .safeAreaInset(edge: .top, spacing: 0) {
                    HeaderView(title: greeting) {
                        ProfileNavigationButton()
                    }
                }
                .navigationTitle("")
                .toolbar(.hidden, for: .navigationBar)
                .onChange(of: translationDirection) { _, _ in prepareTranslator() }
                .task {
                    prepareTranslator()
                }
            }
        }
        .containerBackground(.clear, for: .navigation)
        .background(.clear)
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        if hour < 5 { return "God natt" }
        if hour < 11 { return "God morgon" }
        if hour < 17 { return "God dag" }
        if hour < 22 { return "God kväll" }
        return "God natt"
    }

    private var translatorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Quick translate", systemImage: "translate")
                .font(.headline)
                .foregroundStyle(CozyTheme.forestMoss)

            Picker("Translation direction", selection: $translationDirection) {
                ForEach(TranslationDirection.allCases) { direction in
                    Text(direction.rawValue).tag(direction)
                }
            }
            .pickerStyle(.segmented)
            .tint(CozyTheme.forestMoss)

            TextField("Type a word or phrase…", text: $translationInput, axis: .vertical)
                .lineLimit(2...4)
                .focused($isTranslationFocused)
                .submitLabel(.done)
                .onChange(of: translationInput) { oldValue, newValue in
                    guard newValue.count == oldValue.count + 1 else { return }
                    var submittedText: String?
                    for newlineIndex in newValue.indices where newValue[newlineIndex].isNewline {
                        var candidate = newValue
                        candidate.remove(at: newlineIndex)
                        if candidate == oldValue {
                            submittedText = candidate
                            break
                        }
                    }
                    guard let submittedText else { return }
                    translationInput = submittedText
                    translate()
                }
                .foregroundStyle(CozyTheme.espressoBrown)
                .tint(CozyTheme.forestMoss)
                .padding(14)
                .background(CozyTheme.quickTranslateInput, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(CozyTheme.surfaceOutline))

            Button(action: translate) {
                HStack {
                    if isTranslating { ProgressView().tint(.white) }
                    Text(isTranslating ? "Translating…" : "Translate")
                    Spacer()
                    Image(systemName: "arrow.left.arrow.right")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(CozyTheme.forestMoss, in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(CozyTheme.surfaceOutline))
            }
            .buttonStyle(.plain)
            .disabled(isTranslating || translationInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || translatorSession == nil)

            if !translationResult.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Text(translationResult)
                        .font(.body.weight(.medium))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                    SpeakButton(text: translationResult, language: translationDirection.speechLanguage)
                        .fixedSize()
                        .accessibilityLabel("Play translated sentence")
                }
                .padding(14)
                .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(CozyTheme.surfaceOutline))
            }
            if !translationError.isEmpty {
                Text(translationError)
                    .font(.caption)
                    .foregroundStyle(CozyTheme.warmTerracotta)
            }
        }
        .padding(18)
        .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(CozyTheme.surfaceOutline))
        
        .shadow(color: CozyTheme.espressoBrown.opacity(0.06), radius: 14, x: 0, y: 6)
    }

    private var phraseCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Phrase of the day", systemImage: "quote.opening")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(CozyTheme.forestMoss)
            Text(phraseOfTheDay.0)
                .font(.system(size: 27, weight: .semibold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoBrown)
            Text(phraseOfTheDay.1)
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(CozyTheme.surfaceOutline))
        
    }

    private var factCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Swedish culture", systemImage: "globe.europe.africa.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(CozyTheme.forestMoss)
            Text(factOfTheDay.0)
                .font(.system(size: 27, weight: .semibold, design: .rounded))
                .foregroundStyle(CozyTheme.espressoBrown)
            Text(factOfTheDay.1)
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(CozyTheme.surfaceOutline))
        
    }

    private func prepareTranslator() {
        guard case .available = SystemLanguageModel.default.availability else {
            translationError = "Apple Intelligence isn’t available right now."
            return
        }
        translatorSession = LanguageModelSession(instructions: """
            \(translationDirection.instruction) Preserve the meaning and tone. Return only the translation.
            """)
    }

    private func translate() {
        isTranslationFocused = false
        let text = translationInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isTranslating, !text.isEmpty, let translatorSession else { return }
        isTranslating = true
        translationError = ""
        Task {
            defer { isTranslating = false }
            do {
                let response = try await translatorSession.respond(to: text)
                translationResult = response.content
            } catch {
                translationError = "Couldn’t translate that just now. Try again in a moment."
            }
        }
    }
}

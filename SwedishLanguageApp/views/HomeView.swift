import SwiftUI
import SwiftData
import FoundationModels

struct CallProfileActions: View {
    let onCall: () -> Void
    var isCallEnabled = true

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onCall) {
                Image(systemName: "phone.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(CozyTheme.forestMoss, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!isCallEnabled)
            .opacity(isCallEnabled ? 1 : 0.45)
            .accessibilityLabel("Call Agneta")

            NavigationLink {
                ProfileView()
            } label: {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 19, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(CozyTheme.forestMoss)
                    .frame(width: 34, height: 34)
                    .background(CozyTheme.toastedAlmond.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open profile")
        }
        .accessibilityElement(children: .contain)
    }
}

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
}

struct HomeView: View {
    @State var tutor: SwedishTutorModel
    @State private var translationDirection = TranslationDirection.englishToSwedish
    @State private var isTamaCallPresented = false
    @State private var translationInput = ""
    @State private var translationResult = ""
    @State private var isTranslating = false
    @State private var translatorSession: LanguageModelSession?
    @State private var translationError = ""
    @FocusState private var isTranslationFocused: Bool
    @Query private var allStats: [UserStats]
    @Query private var allWords: [SwedishWord]

    private var stats: UserStats? { allStats.first }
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
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(greeting)
                            .font(.system(size: 30, weight: .bold, design: .serif))
                            .foregroundStyle(CozyTheme.espressoBrown)
                        Text("A little Swedish for your day.")
                            .font(.subheadline)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                    }
                    .padding(.top, 10)

                    translatorCard

                    HStack {
                        Text("Your Swedish feed")
                            .font(.system(size: 23, weight: .bold, design: .serif))
                            .foregroundStyle(CozyTheme.espressoBrown)
                        Spacer()
                        Image(systemName: "sparkles")
                            .foregroundStyle(CozyTheme.warmTerracotta)
                    }
                    .padding(.top, 2)

                    phraseCard
                    factCard
                    progressCard
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(AppBackground())
            .navigationTitle("")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Hej! 👋")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    CallProfileActions(onCall: {
                        isTranslationFocused = false
                        isTamaCallPresented = true
                    }, isCallEnabled: tutor.isReady)
                }
            }
            .fullScreenCover(isPresented: $isTamaCallPresented) {
                TamaCallView(tutor: tutor)
            }
            .onChange(of: translationDirection) { _, _ in prepareTranslator() }
            .task {
                await tutor.prepare()
                prepareTranslator()
            }
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: .now)
        if hour < 11 { return "Good morning" }
        if hour < 17 { return "Good day" }
        return "Good evening"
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
                .padding(14)
                .background(CozyTheme.warmOat.opacity(0.8), in: RoundedRectangle(cornerRadius: 16))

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
            }
            .buttonStyle(.plain)
            .disabled(isTranslating || translationInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || translatorSession == nil)

            if !translationResult.isEmpty {
                Text(translationResult)
                    .font(.body.weight(.medium))
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CozyTheme.honeyAmber.opacity(0.24), in: RoundedRectangle(cornerRadius: 15))
                    .textSelection(.enabled)
            }
            if !translationError.isEmpty {
                Text(translationError)
                    .font(.caption)
                    .foregroundStyle(CozyTheme.warmTerracotta)
            }
            if translatorSession == nil && translationError.isEmpty {
                Text("Translation needs Apple Intelligence on this device.")
                    .font(.caption)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
        }
        .padding(18)
        .background(CozyTheme.linenCream.opacity(0.96), in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.8)))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.06), radius: 14, x: 0, y: 6)
    }

    private var phraseCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Phrase of the day", systemImage: "quote.opening")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(CozyTheme.forestMoss)
                Spacer()
                Text("TODAY")
                    .font(.caption2.weight(.bold))
                    .tracking(1)
                    .foregroundStyle(CozyTheme.warmTerracotta)
            }
            Text(phraseOfTheDay.0)
                .font(.system(size: 27, weight: .semibold, design: .serif))
                .foregroundStyle(CozyTheme.espressoBrown)
            Text(phraseOfTheDay.1)
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
            HStack(spacing: 8) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(CozyTheme.honeyAmber)
                Text("Swedes use this when something feels pleasantly warm and inviting.")
                    .font(.caption)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
            .padding(.top, 4)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.linenCream.opacity(0.96), in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.8)))
    }

    private var factCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("A little Swedish culture", systemImage: "globe.europe.africa.fill")
                .font(.caption.weight(.semibold))
                .foregroundStyle(CozyTheme.warmTerracotta)
            Text(factOfTheDay.0)
                .font(.system(size: 20, weight: .semibold, design: .serif))
                .foregroundStyle(CozyTheme.espressoBrown)
            Text(factOfTheDay.1)
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.honeyAmber.opacity(0.20), in: RoundedRectangle(cornerRadius: 24))
    }

    private var progressCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "books.vertical.fill")
                .font(.title2)
                .foregroundStyle(CozyTheme.forestMoss)
                .frame(width: 48, height: 48)
                .background(CozyTheme.softOlive.opacity(0.16), in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("Your learning corner")
                    .font(.headline)
                    .foregroundStyle(CozyTheme.espressoBrown)
                Text("\(stats?.completedLessonIDs.count ?? 0) lessons finished · \(allWords.count) words to explore")
                    .font(.caption)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.linenCream.opacity(0.96), in: RoundedRectangle(cornerRadius: 22))
    }

    private func prepareTranslator() {
        guard case .available = SystemLanguageModel.default.availability else {
            translationError = "Apple Intelligence isn’t available right now."
            return
        }
        translatorSession = LanguageModelSession(instructions: """
            \(translationDirection.instruction) Preserve meaning and tone. Return only the translation,
            with a brief alternate phrasing if useful. Do not add a lesson or commentary.
            """)
    }

    private func translate() {
        let text = translationInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let translatorSession else { return }
        isTranslationFocused = false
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

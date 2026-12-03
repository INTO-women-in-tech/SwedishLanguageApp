import SwiftUI
import FoundationModels
import Combine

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
    @State private var dailyPhrase = DailyContentService.fallbackPhrase()
    @State private var dailyFact = DailyContentService.fallbackFact()
    @State private var isLoadingDailyContent = false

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
                    HeaderView(title: greeting, showsStudyTimer: false) {
                        HStack(spacing: 10) {
                            WeatherHeaderButton()
                            ProfileNavigationButton()
                        }
                    }
                }
                .navigationTitle("")
                .toolbar(.hidden, for: .navigationBar)
                .onChange(of: translationDirection) { _, _ in prepareTranslator() }
                .task {
                    prepareTranslator()
                    await loadDailyContent()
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
            .disabled(isTranslating || translationInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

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
            HStack(spacing: 8) {
                Label("Phrase of the day", systemImage: "quote.opening")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CozyTheme.forestMoss)
                Spacer(minLength: 0)
                if isLoadingDailyContent {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(CozyTheme.forestMoss)
                        .accessibilityLabel("Loading phrase of the day")
                }
            }
            Text(dailyPhrase.swedish)
                .font(.system(size: 25, weight: .semibold, design: .default))
                .foregroundStyle(CozyTheme.espressoBrown)
                .fixedSize(horizontal: false, vertical: true)
            Text(dailyPhrase.english)
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
                .fixedSize(horizontal: false, vertical: true)
            if let sourceURL = dailyPhrase.sourceURL {
                Link(destination: sourceURL) {
                    Label("Tatoeba", systemImage: "arrow.up.right.square")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(CozyTheme.surfaceOutline))
        
    }

    private var factCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Label("Swedish culture", systemImage: "globe.europe.africa.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CozyTheme.forestMoss)
                Spacer(minLength: 0)
                if isLoadingDailyContent {
                    ProgressView()
                        .controlSize(.mini)
                        .tint(CozyTheme.forestMoss)
                        .accessibilityLabel("Loading culture fact")
                }
            }

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(dailyFact.title)
                        .font(.system(size: 25, weight: .semibold, design: .default))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(dailyFact.detail)
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let imageURL = dailyFact.imageURL {
                    AsyncImage(url: imageURL) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        case .failure:
                            factImagePlaceholder
                        case .empty:
                            ZStack {
                                CozyTheme.warmOat
                                ProgressView()
                                    .controlSize(.mini)
                                    .tint(CozyTheme.forestMoss)
                            }
                        @unknown default:
                            factImagePlaceholder
                        }
                    }
                    .frame(width: 72, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(CozyTheme.surfaceOutline)
                    )
                    .accessibilityLabel("Image for \(dailyFact.title)")
                }
            }

            if let sourceURL = dailyFact.sourceURL {
                Link(destination: sourceURL) {
                    Label("Read on Wikipedia", systemImage: "arrow.up.right.square")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(CozyTheme.surfaceOutline))
        
    }

    private var factImagePlaceholder: some View {
        ZStack {
            CozyTheme.warmOat
            Image(systemName: "photo")
                .font(.system(size: 22, weight: .light, design: .default))
                .foregroundStyle(CozyTheme.mutedCocoa.opacity(0.6))
        }
    }

    private func loadDailyContent() async {
        let phraseCache = DailyContentService.cachedPhrase()
        let factCache = DailyContentService.cachedFact()
        dailyPhrase = phraseCache.phrase
        dailyFact = factCache.fact

        let needsPhrase = !phraseCache.isFresh
        let needsFact = !factCache.isFresh
        guard needsPhrase || needsFact else { return }

        isLoadingDailyContent = true

        if needsPhrase && needsFact {
            async let phraseResult = DailyContentService.fetchPhrase()
            async let factResult = DailyContentService.fetchFact()
            let phrase = await phraseResult
            let fact = await factResult
            if let phrase { dailyPhrase = phrase }
            if let fact { dailyFact = fact }
        } else if needsPhrase {
            if let phrase = await DailyContentService.fetchPhrase() {
                dailyPhrase = phrase
            }
        } else if needsFact {
            if let fact = await DailyContentService.fetchFact() {
                dailyFact = fact
            }
        }

        // Mark the check even when the request failed so a new attempt is only
        // made on the next calendar day.
        if needsPhrase { DailyContentService.markPhraseChecked() }
        if needsFact { DailyContentService.markFactChecked() }

        isLoadingDailyContent = false
    }

    private func prepareTranslator() {
        // Translation is handled by AppTranslationService (Google online, on-device fallback).
    }

    private func translate() {
        isTranslationFocused = false
        let text = translationInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isTranslating, !text.isEmpty else { return }
        isTranslating = true
        translationError = ""
        Task {
            defer { isTranslating = false }
            do {
                if let dictionaryTranslation = try await dictionaryTranslation(for: text) {
                    translationResult = dictionaryTranslation
                    return
                }
                let from = translationDirection == .englishToSwedish ? "en" : "sv"
                let to = translationDirection == .englishToSwedish ? "sv" : "en"
                translationResult = try await AppTranslationService.translate(text, from: from, to: to)
            } catch {
                translationError = "Couldn’t translate that just now. Try again in a moment."
            }
        }
    }



// MARK: - Study Timer



    private func dictionaryTranslation(for text: String) async throws -> String? {
        switch translationDirection {
        case .swedishToEnglish:
            guard let entry = try await FolketsDictionaryStore.shared.entry(forHeadword: text),
                  !entry.translations.isEmpty else { return nil }
            return entry.translations.joined(separator: ", ")
        case .englishToSwedish:
            guard let entry = try await FolketsDictionaryStore.shared.entry(forEnglishTranslation: text) else {
                return nil
            }
            return entry.headword
        }
    }
}

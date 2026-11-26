import SwiftUI
import SwiftData

struct DictionaryView: View {
    @Binding var isSearchFocused: Bool
    @FocusState private var searchFocused: Bool
    @State private var searchText = ""
    @State private var entries: [FolketsDictionaryEntry] = []
    @State private var letterEntries: [FolketsDictionaryEntry] = []
    @State private var expandedLetter: String?
    @State private var dictionaryError: String?
    @State private var searchTask: Task<Void, Never>?
    @State private var letterTask: Task<Void, Never>?

    private let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖ").map(String.init)

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                DictionarySearchBar(text: $searchText, isFocused: $searchFocused)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                if trimmedSearchText.isEmpty && dictionaryError == nil {
                    DictionaryAlphabetPicker(
                        letters: alphabet,
                        selectedLetter: expandedLetter,
                        onSelect: toggleLetter
                    )
                    .padding(.horizontal, 12)
                }

                if let dictionaryError {
                    ContentUnavailableView(
                        "Dictionary unavailable",
                        systemImage: "exclamationmark.triangle",
                        description: Text(dictionaryError)
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if trimmedSearchText.isEmpty {
                    if let expandedLetter {
                        if letterEntries.isEmpty {
                            ProgressView("Loading words…")
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            dictionaryList(letterEntries, section: expandedLetter)
                        }
                    } else {
                        ContentUnavailableView(
                            "Browse by letter",
                            systemImage: "character.book.closed",
                            description: Text("Choose a letter to see its dictionary words.")
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else if entries.isEmpty {
                    ContentUnavailableView(
                        "No matches",
                        systemImage: "character.book.closed",
                        description: Text("Try another Swedish or English search.")
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    dictionaryList(entries, section: "Matches")
                }
            }
            .background { AppBackground() }
            .onChange(of: searchFocused) { _, focused in
                isSearchFocused = focused
            }
            .onChange(of: isSearchFocused) { _, focused in
                if !focused { searchFocused = false }
            }
            .navigationTitle("")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    CozyNavigationTitle(title: "Dictionary")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ProfileNavigationButton()
                }
            }
            .onChange(of: searchText) { _, query in
                if !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    expandedLetter = nil
                    letterEntries = []
                }
                loadDictionaryEntries(matching: query)
            }
            .task {
                loadDictionaryEntries(matching: searchText)
            }
            .onDisappear {
                searchTask?.cancel()
                letterTask?.cancel()
            }
        }
    }

    @ViewBuilder
    private func dictionaryList(_ items: [FolketsDictionaryEntry], section: String) -> some View {
        List {
            Section(section) {
                ForEach(items) { entry in
                    NavigationLink {
                        FolketsDictionaryEntryView(entry: entry)
                            .onAppear { searchFocused = false }
                    } label: {
                        FolketsDictionaryResultRow(entry: entry)
                    }
                    .listRowBackground(CozyTheme.linenCream.opacity(0.82))
                }
            }
        }
        .scrollContentBackground(.hidden)
        .listStyle(.plain)
        .scrollDismissesKeyboard(.interactively)
    }

    private func toggleLetter(_ letter: String) {
        letterTask?.cancel()
        guard expandedLetter != letter else {
            expandedLetter = nil
            letterEntries = []
            return
        }

        expandedLetter = letter
        letterEntries = []
        letterTask = Task {
            do {
                let results = try await FolketsDictionaryStore.shared.entries(forLetter: letter)
                guard !Task.isCancelled else { return }
                letterEntries = results
                dictionaryError = nil
            } catch {
                guard !Task.isCancelled else { return }
                dictionaryError = error.localizedDescription
            }
        }
    }

    private func loadDictionaryEntries(matching query: String) {
        searchTask?.cancel()
        let normalizedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedQuery.isEmpty else {
            entries = []
            dictionaryError = nil
            return
        }

        searchTask = Task {
            do {
                let results = try await FolketsDictionaryStore.shared.search(normalizedQuery)
                guard !Task.isCancelled else { return }
                entries = results
                dictionaryError = nil
            } catch {
                guard !Task.isCancelled else { return }
                entries = []
                dictionaryError = error.localizedDescription
            }
        }
    }
}

private struct DictionaryAlphabetPicker: View {
    let letters: [String]
    let selectedLetter: String?
    let onSelect: (String) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(letters, id: \.self) { letter in
                    Button {
                        onSelect(letter)
                    } label: {
                        Text(letter)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(selectedLetter == letter ? CozyTheme.linenCream : CozyTheme.espressoBrown)
                            .frame(width: 38, height: 38)
                            .background(
                                selectedLetter == letter ? CozyTheme.forestMoss : CozyTheme.linenCream.opacity(0.85),
                                in: Circle()
                            )
                            .overlay(Circle().strokeBorder(CozyTheme.toastedAlmond, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Show words beginning with \(letter)")
                    .accessibilityAddTraits(selectedLetter == letter ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
    }
}

private struct FolketsDictionaryResultRow: View {
    let entry: FolketsDictionaryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(entry.headword)
                    .font(.system(.body, design: .serif).weight(.semibold))
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .lineLimit(2)
                Spacer(minLength: 4)
                if !entry.partOfSpeech.isEmpty {
                    Text(entry.partOfSpeech)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(CozyTheme.warmTerracotta)
                }
            }
            if !entry.translations.isEmpty {
                Text(entry.englishSummary)
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
                    .lineLimit(2)
            }
            if let definition = entry.swedishDefinitions.first {
                Text(definition)
                    .font(.caption)
                    .foregroundStyle(CozyTheme.mutedCocoa)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct FolketsDictionaryEntryView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var flashcardWord: SwedishWord?
    let entry: FolketsDictionaryEntry

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("SWEDISH")
                        .font(.caption.bold())
                        .tracking(1.2)
                        .foregroundStyle(CozyTheme.warmTerracotta)
                    HStack(alignment: .center, spacing: 14) {
                        Text(entry.headword)
                            .font(.system(size: 34, weight: .bold, design: .serif))
                            .foregroundStyle(CozyTheme.espressoBrown)
                            .lineLimit(2)
                            .minimumScaleFactor(0.78)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        SpeakButton(text: entry.headword)
                            .fixedSize()
                    }
                    HStack(spacing: 10) {
                        if !entry.partOfSpeech.isEmpty {
                            Text(entry.partOfSpeech)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CozyTheme.forestMoss)
                        }
                        if !entry.pronunciation.isEmpty {
                            Text(entry.pronunciation)
                                .font(.subheadline)
                                .foregroundStyle(CozyTheme.mutedCocoa)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
                .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 22))

                detailCardIfPresent("English", values: entry.translations)
                detailCardIfPresent("Swedish meaning", values: entry.swedishDefinitions)
                detailCardIfPresent("Forms", values: entry.inflections)

                if !entry.examples.isEmpty {
                    FolketsExampleCard(title: "Examples", examples: entry.examples)
                }
                if !entry.idioms.isEmpty {
                    FolketsExampleCard(title: "Idioms", examples: entry.idioms)
                }
                if !entry.synonyms.isEmpty {
                    DictionaryDetailCard(
                        title: "Synonyms",
                        values: entry.synonyms.map(\.word)
                    )
                }

                Button(action: toggleFlashcard) {
                    Label(
                        flashcardWord?.isBookmarked == true ? "Saved to flashcards" : "Add to flashcards",
                        systemImage: flashcardWord?.isBookmarked == true ? "bookmark.fill" : "bookmark"
                    )
                    .font(.headline)
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                }
                .buttonStyle(.glass(.regular))
                .tint(flashcardWord?.isBookmarked == true ? CozyTheme.honeyAmber : CozyTheme.forestMoss)
            }
            .padding(18)
            .padding(.bottom, 100)
        }
        .navigationTitle(entry.headword)
        .toolbarTitleDisplayMode(.inline)
        .task { loadFlashcardWord() }
    }

    @ViewBuilder
    private func detailCardIfPresent(_ title: String, values: [String]) -> some View {
        if !values.isEmpty {
            DictionaryDetailCard(title: title, values: values)
        }
    }

    private func loadFlashcardWord() {
        let headword = entry.headword
        var descriptor = FetchDescriptor<SwedishWord>(predicate: #Predicate { $0.text == headword })
        descriptor.fetchLimit = 1
        flashcardWord = try? modelContext.fetch(descriptor).first
    }

    private func toggleFlashcard() {
        if flashcardWord == nil {
            let word = SwedishWord(
                text: entry.headword,
                translation: entry.translations.first ?? entry.swedishDefinitions.first ?? "",
                phoneticGuide: entry.pronunciation,
                audioFileName: "",
                lessonID: "dictionary"
            )
            modelContext.insert(word)
            flashcardWord = word
        }
        flashcardWord?.toggleBookmark()
        try? modelContext.save()
    }
}

private struct FolketsExampleCard: View {
    let title: String
    let examples: [FolketsDictionaryEntry.Example]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)
            ForEach(Array(examples.enumerated()), id: \.offset) { _, example in
                VStack(alignment: .leading, spacing: 4) {
                    Text(example.swedish)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CozyTheme.warmCharcoal)
                    if let english = example.english, !english.isEmpty {
                        Text(english)
                            .font(.subheadline)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 22))
    }
}

private struct DictionaryDetailCard: View {
    let title: String
    let values: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)
            ForEach(Array(values.enumerated()), id: \.offset) { _, value in
                Text(value)
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.warmCharcoal)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 22))
    }
}

private struct DictionarySearchBar: View {
    @Binding var text: String
    @FocusState.Binding var isFocused: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(CozyTheme.forestMoss)
            TextField("Swedish or English", text: $text)
                .focused($isFocused)
                .submitLabel(.search)
                .onSubmit { isFocused = false }
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            } else {
                Image(systemName: "magnifyingglass")
                    .opacity(0)
                    .accessibilityHidden(true)
            }
        }
        .font(.body)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(CozyTheme.linenCream.opacity(0.9), in: Capsule())
        .overlay(Capsule().strokeBorder(CozyTheme.toastedAlmond, lineWidth: 1))
    }
}

private struct DictionaryResultRow: View {
    let word: SwedishWord

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(word.text)
                    .font(.system(.body, design: .serif).weight(.semibold))
                    .foregroundStyle(CozyTheme.espressoBrown)
                Text(word.translation)
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
            Spacer()
            if word.isBookmarked {
                Image(systemName: "bookmark.fill")
                    .foregroundStyle(CozyTheme.honeyAmber)
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(.vertical, 4)
    }
}

private struct DictionaryEntryView: View {
    let word: SwedishWord

    private var lexiconEntry: DictionaryLexiconEntry? {
        DictionaryLexiconEntry.entry(for: word.text)
    }

    private var verbForms: VerbConjugation? {
        SwedishWord.freeTimeVerbs.first {
            $0.infinitive.localizedCaseInsensitiveCompare(word.text) == .orderedSame
        }
    }

    private var isVerb: Bool {
        lexiconEntry?.partOfSpeech == "Verb"
            || word.translation.localizedCaseInsensitiveHasPrefix("to ")
    }

    private var nounGender: String? {
        DictionaryGrammar.nounGenders[word.text.lowercased(with: Locale(identifier: "sv_SE"))]
    }

    var body: some View {
        ZStack {
            Color.clear
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    DictionaryWordHeader(word: word)
                    DictionaryMeaningCard(translation: word.translation)
                    DictionaryGrammarCard(
                        word: word,
                        entry: lexiconEntry,
                        fallbackVerbForms: verbForms,
                        fallbackGender: nounGender,
                        isVerb: isVerb
                    )
                    Button {
                        word.toggleBookmark()
                    } label: {
                        Label(
                            word.isBookmarked ? "Saved to flashcards" : "Add to flashcards",
                            systemImage: word.isBookmarked ? "bookmark.fill" : "bookmark"
                        )
                        .font(.headline)
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                    }
                    .buttonStyle(.glass(.regular))
                    .tint(word.isBookmarked ? CozyTheme.honeyAmber : CozyTheme.forestMoss)
                }
                .padding(18)
                .padding(.bottom, 100)
            }
        }
        .navigationTitle(word.text)
        .toolbarTitleDisplayMode(.inline)
    }
}

private struct DictionaryWordHeader: View {
    let word: SwedishWord

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SWEDISH")
                .font(.caption.bold())
                .tracking(1.2)
                .foregroundStyle(CozyTheme.warmTerracotta)
            HStack(alignment: .center, spacing: 14) {
                Text(word.text)
                    .font(.system(size: 36, weight: .bold, design: .serif))
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SpeakButton(text: word.text)
                    .fixedSize()
            }
            if !word.phoneticGuide.isEmpty {
                Text(word.phoneticGuide.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 22))
    }
}

private struct DictionaryMeaningCard: View {
    let translation: String

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Meaning")
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)
            Text(translation)
                .font(.title3)
                .foregroundStyle(CozyTheme.warmCharcoal)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 22))
    }
}

private struct DictionaryGrammarCard: View {
    let word: SwedishWord
    let entry: DictionaryLexiconEntry?
    let fallbackVerbForms: VerbConjugation?
    let fallbackGender: String?
    let isVerb: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Grammar")
                .font(.headline)
                .foregroundStyle(CozyTheme.espressoBrown)

            if let entry {
                render(entry)
            } else if let fallbackVerbForms {
                grammarRow("Part of speech", "Verb")
                grammarRow("Infinitive", fallbackVerbForms.infinitive)
                grammarRow("Present", fallbackVerbForms.present)
                grammarRow("Past", fallbackVerbForms.past)
                grammarRow("Supine", fallbackVerbForms.supine)
                grammarRow("Future", "ska / kommer att + infinitive")
            } else if isVerb {
                grammarRow("Part of speech", "Verb")
                grammarRow("Future", "ska / kommer att + infinitive")
                Text("Other verb forms are not listed yet.")
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            } else if let fallbackGender {
                grammarRow("Part of speech", "Noun")
                grammarRow("Gender", fallbackGender)
                Text("Plural forms are not listed yet.")
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            } else {
                Text("Grammar details are not available for this word yet.")
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 22))
    }

    @ViewBuilder
    private func render(_ entry: DictionaryLexiconEntry) -> some View {
        grammarRow("Part of speech", entry.partOfSpeech)
        switch entry.partOfSpeech {
        case "Verb":
            grammarRow("Infinitive", word.text)
            if let present = entry.present { grammarRow("Present", present) }
            if let past = entry.past { grammarRow("Past", past) }
            if let supine = entry.supine { grammarRow("Supine", supine) }
            grammarRow("Future", "ska / kommer att + infinitive")
            let perfectExample = entry.supine.map { "har \($0)" } ?? "har + supine"
            Text("The present perfect uses har + supine, for example: \(perfectExample).")
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
        case "Noun":
            if let gender = entry.gender { grammarRow("Gender", gender) }
            if let plural = entry.plural { grammarRow("Plural", plural) }
            Text("The definite form takes a suffix: en bil → bilen; ett hus → huset.")
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
        case "Adjective":
            grammarRow("En-word", word.text)
            if let form = entry.adjectiveEtt { grammarRow("Ett-word", form) }
            if let form = entry.adjectivePlural { grammarRow("Plural / definite", form) }
            if let form = entry.comparative { grammarRow("Comparative", form) }
            if let form = entry.superlative { grammarRow("Superlative", form) }
        default:
            Text("Future is usually formed with ska or kommer att + infinitive.")
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
        }
    }

    private func grammarRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(title)
                .foregroundStyle(CozyTheme.mutedCocoa)
            Spacer(minLength: 8)
            Text(value)
                .fontWeight(.semibold)
                .multilineTextAlignment(.trailing)

                .foregroundStyle(CozyTheme.espressoBrown)
        }
        .font(.subheadline)
    }
}

private extension String {
    func localizedCaseInsensitiveHasPrefix(_ prefix: String) -> Bool {
        range(of: prefix, options: [.anchored, .caseInsensitive, .diacriticInsensitive]) != nil
    }
}

private enum DictionaryGrammar {
    static let nounGenders: [String: String] = [
        "kaffe": "en",
        "te": "ett",
        "vatten": "ett",
        "bröd": "ett",
        "smör": "ett",
        "ost": "en",
        "köttbullar": "plural",
        "lax": "en",
        "meny": "en",
        "notan": "en (definite form)",
        "flygplats": "en",
        "tåg": "ett",
        "buss": "en",
        "hotell": "ett",
        "karta": "en",
        "billett": "en",
        "hjälp": "en",
        "mamma": "en",
        "pappa": "en",
        "syster": "en",
        "bror": "en",
        "farmor": "en",
        "farfar": "en",
        "barn": "ett",
        "vän": "en",
        "man": "en",
        "fru": "en",
        "film": "en",
        "spel": "ett",
        "trädgård": "en",
        "fotboll": "en",
        "skidor": "plural",
        "tennis": "en",
        "gym": "ett",
        "musik": "en",
        "gitarr": "en",
        "piano": "ett",
        "konst": "en",
        "teater": "en",
        "konsert": "en",
        "melodin": "en (definite form)"
    ]
}

struct ProfileView: View {
    @Query private var words: [SwedishWord]
    @Query private var allStats: [UserStats]

    private var stats: UserStats? { allStats.first }
    private var bookmarkedCount: Int { words.filter(\.isBookmarked).count }
    private var completedLessonCount: Int { stats?.completedLessonIDs.count ?? 0 }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 12) {
                            ProfileMetricCard(
                                title: "Vocabulary",
                                value: "\(bookmarkedCount)",
                                detail: "saved words",
                                icon: "bookmark.fill",
                                color: CozyTheme.honeyAmber
                            )
                            ProfileMetricCard(
                                title: "Daily streak",
                                value: "\(stats?.currentStreak ?? 0)",
                                detail: "days",
                                icon: "flame.fill",
                                color: CozyTheme.warmTerracotta
                            )
                        }

                        ProfileMetricCard(
                            title: "Lessons completed",
                            value: "\(completedLessonCount)",
                            detail: "of \(LessonCatalogue.all.count + LessonCatalogue.subcategories.count) lessons",
                            icon: "checkmark.circle.fill",
                            color: CozyTheme.forestMoss
                        )

                        ProfileMetricCard(
                            title: "Learning points",
                            value: "\(stats?.totalXP ?? 0)",
                            detail: "total XP",
                            icon: "sparkles",
                            color: CozyTheme.softOlive
                        )
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 120)
                }
            }
            .navigationTitle("")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    CozyNavigationTitle(title: "Profile")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 24, weight: .medium))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(CozyTheme.forestMoss)
                        .accessibilityHidden(true)
                }
            }
        }
    }
}

private struct ProfileMetricCard: View {
    let title: String
    let value: String
    let detail: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(color)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CozyTheme.warmCharcoal)
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(value)
                    .font(.system(size: 30, weight: .bold, design: .serif))
                    .contentTransition(.numericText())
                    .foregroundStyle(CozyTheme.espressoBrown)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(CozyTheme.mutedCocoa)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .strokeBorder(CozyTheme.toastedAlmond.opacity(0.7), lineWidth: 1)
        }
    }
}

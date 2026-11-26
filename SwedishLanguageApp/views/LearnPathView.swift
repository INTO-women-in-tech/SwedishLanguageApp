import SwiftUI
import SwiftData

private struct LessonTrack: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let lessons: [LessonCatalogue]

    static let all: [LessonTrack] = [
        LessonTrack(
            id: "foundations",
            title: "Start with the basics",
            subtitle: "Build the words you need every day.",
            lessons: LessonCatalogue.all.filter { ["greetings", "numbers", "family"].contains($0.id) }
        ),
        LessonTrack(
            id: "daily",
            title: "Everyday situations",
            subtitle: "Order, travel, and find your way.",
            lessons: LessonCatalogue.all.filter { ["food", "travel"].contains($0.id) }
        ),
        LessonTrack(
            id: "interests",
            title: "Your interests",
            subtitle: "Talk about the things you enjoy.",
            lessons: LessonCatalogue.all.filter { $0.id == "freetime" }
        )
    ]
}

struct LearnPathView: View {
    @Query private var allWords: [SwedishWord]
    @Query private var allStats: [UserStats]
    @Environment(\.modelContext) private var modelContext
    @State private var showingFlashcards = false
    @State private var showingGrammar = false

    private var stats: UserStats? { allStats.first }
    private var completedIDs: Set<String> { Set(stats?.completedLessonIDs ?? []) }
    private var bookmarkedWords: [SwedishWord] { allWords.filter(\.isBookmarked) }
    private var dueWords: [SwedishWord] {
        bookmarkedWords.filter { $0.nextReviewDate <= Date() }
            .sorted { $0.nextReviewDate < $1.nextReviewDate }
    }
    private var reviewWords: [SwedishWord] { bookmarkedWords }
    private var rootLessons: [LessonCatalogue] { LessonTrack.all.flatMap(\.lessons) }
    private var nextLesson: LessonCatalogue {
        rootLessons.first(where: { !completedIDs.contains($0.id) }) ?? rootLessons[0]
    }
    private var completedCount: Int { rootLessons.filter { completedIDs.contains($0.id) }.count }
    private var lessonTopics: [LessonCatalogue] { LessonCatalogue.all + LessonCatalogue.subcategories }
    private var missingLessonTopics: [LessonCatalogue] {
        let wordCounts = Dictionary(grouping: allWords, by: \.lessonID).mapValues(\.count)
        return lessonTopics.filter { topic in
            let requiredCount = topic.id == "numbers" ? 20 : 4
            return (wordCounts[topic.id] ?? 0) < requiredCount
        }
    }
    private var hasCompleteLessonVocabulary: Bool { missingLessonTopics.isEmpty }

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 25) {
                        pathOverview

                        if !hasCompleteLessonVocabulary {
                            starterVocabularyCard
                        }

                        HStack(spacing: 10) {
                            Button { showingFlashcards = true } label: {
                                LearnShortcut(
                                    title: dueWords.isEmpty ? "Saved words" : "Daily review",
                                    detail: dueWords.isEmpty
                                        ? (bookmarkedWords.isEmpty ? "Save words to review them" : "\(bookmarkedWords.count) saved")
                                        : "\(dueWords.count) saved words ready to review",
                                    symbol: "bookmark.fill",
                                    tint: CozyTheme.honeyAmber
                                )
                            }
                            .buttonStyle(.plain)
                            .disabled(reviewWords.isEmpty)
                            .opacity(reviewWords.isEmpty ? 0.75 : 1)

                            Button { showingGrammar = true } label: {
                                LearnShortcut(
                                    title: "Grammar",
                                    detail: "\(GrammarTip.all.count) quick guides",
                                    symbol: "text.book.closed.fill",
                                    tint: CozyTheme.warmTerracotta
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        VStack(alignment: .leading, spacing: 23) {
                            ForEach(LessonTrack.all) { track in
                                VStack(alignment: .leading, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(track.title)
                                            .font(.title3.weight(.bold))
                                            .foregroundStyle(CozyTheme.espressoBrown)
                                        Text(track.subtitle)
                                            .font(.subheadline)
                                            .foregroundStyle(CozyTheme.mutedCocoa)
                                    }

                                    VStack(spacing: 10) {
                                        ForEach(Array(track.lessons.enumerated()), id: \.element.id) { index, lesson in
                                            NavigationLink {
                                                lessonDestination(lesson)
                                            } label: {
                                                LessonPathCard(
                                                    lesson: lesson,
                                                    order: index + 1,
                                                    wordCount: allWords.filter { $0.lessonID == lesson.id }.count,
                                                    isCompleted: completedIDs.contains(lesson.id)
                                                )
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }

                        Text("Each level adds a new challenge: recognize, listen, translate, then build full sentences.")
                            .font(.footnote)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 18)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 120)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    CozyNavigationTitle(title: "Learn")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ProfileNavigationButton()
                }
            }
            .sheet(isPresented: $showingFlashcards) {
                BookmarkedFlashcardsView(words: reviewWords)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showingGrammar) {
                GrammarTipsView()
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
        }
        .scrollContentBackground(.hidden)
    }

    private var pathOverview: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("YOUR SWEDISH PATH")
                        .font(.caption.bold())
                        .tracking(1.2)
                        .foregroundStyle(CozyTheme.warmTerracotta)
                    Text("One small lesson at a time.")
                        .font(.system(size: 27, weight: .bold, design: .serif))
                        .foregroundStyle(CozyTheme.espressoBrown)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "leaf.fill")
                    .font(.system(size: 23, weight: .medium))
                    .foregroundStyle(CozyTheme.forestMoss)
                    .padding(13)
                    .background(CozyTheme.forestMoss.opacity(0.1), in: Circle())
            }

            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .foregroundStyle(CozyTheme.warmTerracotta)
                Text("Choose · Listen · Translate · Build")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CozyTheme.warmCharcoal)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            ProgressView(value: Double(completedCount), total: Double(max(rootLessons.count, 1)))
                .tint(CozyTheme.forestMoss)

            HStack {
                Text("\(completedCount) of \(rootLessons.count) topics completed")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(CozyTheme.mutedCocoa)
                Spacer()
                Text("LEVELS")
                    .font(.caption2.bold())
                    .tracking(1)
                    .foregroundStyle(CozyTheme.forestMoss)
            }

            if !allWords.isEmpty {
                NavigationLink {
                    lessonDestination(nextLesson)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.fill")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(CozyTheme.forestMoss, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(completedCount == 0 ? "Start learning" : "Continue your path")
                                .font(.headline.weight(.semibold))
                                .foregroundStyle(CozyTheme.espressoBrown)
                            Text("\(nextLesson.title) · Level \(level(for: nextLesson.id))")
                                .font(.subheadline)
                                .foregroundStyle(CozyTheme.mutedCocoa)
                        }
                        Spacer()
                        Image(systemName: "arrow.right")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(CozyTheme.forestMoss)
                    }
                    .padding(13)
                    .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 18))
                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(18)
                    .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 25))
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 25))
        .overlay(RoundedRectangle(cornerRadius: 25).strokeBorder(CozyTheme.toastedAlmond.opacity(0.7)))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 12, x: 0, y: 5)
    }

    private var starterVocabularyCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(CozyTheme.forestMoss)
            Text("Complete your lesson topics")
                .font(.title3.weight(.bold))
                .foregroundStyle(CozyTheme.espressoBrown)
            Text("\(missingLessonTopics.count) topics need their starter words so each lesson stays focused on its category.")
                .font(.subheadline)
                .foregroundStyle(CozyTheme.mutedCocoa)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: loadStarterVocabulary) {
                Label("Add topic vocabulary", systemImage: "plus.circle.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.glassProminent)
            .tint(CozyTheme.forestMoss)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 23))
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 23))
        .overlay(RoundedRectangle(cornerRadius: 23).strokeBorder(CozyTheme.toastedAlmond.opacity(0.65)))
    }

    private func loadStarterVocabulary() {
        let locale = Locale(identifier: "sv_SE")
        for word in allWords {
            let key = word.text.folding(
                options: [.caseInsensitive, .diacriticInsensitive],
                locale: locale
            )
            switch (word.lessonID, key) {
            case ("numbers", "hundra"):
                word.lessonID = "dictionary"
            case ("travel", "billett"):
                word.text = "Biljett"
                word.translation = "Ticket"
                word.phoneticGuide = "/bil-yet/"
            case ("freetime_hobbies", "stricka"):
                word.text = "Sticka"
                word.translation = "To knit"
                word.phoneticGuide = "/stik-ah/"
            case ("freetime_hobbies", "laga"):
                word.text = "Virka"
                word.translation = "To crochet"
                word.phoneticGuide = "/veer-kah/"
            default:
                break
            }
        }

        var existingWords = Dictionary(grouping: allWords) {
            $0.text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        }

        for starterWord in SwedishWord.seedAll() {
            let key = starterWord.text.folding(
                options: [.caseInsensitive, .diacriticInsensitive],
                locale: locale
            )
            if let existing = existingWords[key]?.first {
                existing.lessonID = starterWord.lessonID
            } else {
                modelContext.insert(starterWord)
                existingWords[key] = [starterWord]
            }
        }

        if allStats.isEmpty { modelContext.insert(UserStats()) }
        try? modelContext.save()
    }

    @ViewBuilder
    private func lessonDestination(_ lesson: LessonCatalogue) -> some View {
        if lesson.subcategoryIDs.isEmpty {
            LessonView(
                viewModel: LessonViewModel(
                    words: allWords.filter { $0.lessonID == lesson.id },
                    allWords: allWords
                ),
                lessonTitle: lesson.title,
                lessonID: lesson.id,
                onComplete: { recordLessonCompleted(lessonID: lesson.id) }
            )
        } else {
            LearnTrackDetailView(lesson: lesson, allWords: allWords)
        }
    }

    private func level(for lessonID: String) -> Int {
        max(1, UserDefaults.standard.integer(forKey: "lesson.level.\(lessonID)"))
    }

    private func recordLessonCompleted(lessonID: String) {
        if let stats {
            stats.recordLessonCompleted(lessonID: lessonID)
        } else {
            let newStats = UserStats()
            modelContext.insert(newStats)
            newStats.recordLessonCompleted(lessonID: lessonID)
        }
    }
}

private struct LessonPathCard: View {
    @AppStorage private var level: Int

    let lesson: LessonCatalogue
    let order: Int
    let wordCount: Int
    let isCompleted: Bool

    init(lesson: LessonCatalogue, order: Int, wordCount: Int, isCompleted: Bool) {
        self.lesson = lesson
        self.order = order
        self.wordCount = wordCount
        self.isCompleted = isCompleted
        _level = AppStorage(wrappedValue: 1, "lesson.level.\(lesson.id)")
    }

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 15)
                    .fill(lesson.accentColor.opacity(0.15))
                    .frame(width: 50, height: 50)
                Image(systemName: lesson.iconName)
                    .font(.system(size: 19, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(lesson.accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(String(format: "%02d", order))
                        .font(.caption2.bold())
                        .foregroundStyle(CozyTheme.warmTerracotta)
                    Text(lesson.title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                    if isCompleted {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(CozyTheme.forestMoss)
                    }
                }
                Text(lesson.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
                    .lineLimit(1)
                HStack(spacing: 7) {
                    Text("Level \(max(1, level))")
                    Text("·")
                    Text(lesson.subcategoryIDs.isEmpty ? "\(wordCount) words" : "\(lesson.subcategoryIDs.count) guided topics")
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(CozyTheme.forestMoss)
            }

            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(CozyTheme.mutedCocoa.opacity(0.7))
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 21))
                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 21))
        .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(CozyTheme.toastedAlmond.opacity(0.6)))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.045), radius: 8, x: 0, y: 3)
    }
}

private struct LearnShortcut: View {
    let title: String
    let detail: String
    let symbol: String
    let tint: Color

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.13), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CozyTheme.espressoBrown)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(CozyTheme.mutedCocoa)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 17))
                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(CozyTheme.toastedAlmond.opacity(0.6)))
    }
}

private struct LearnTrackDetailView: View {
    let lesson: LessonCatalogue
    let allWords: [SwedishWord]

    @Query private var allStats: [UserStats]
    @Environment(\.modelContext) private var modelContext
    @AppStorage private var level: Int

    private var completedIDs: Set<String> { Set(allStats.first?.completedLessonIDs ?? []) }
    private var coreWords: [SwedishWord] { allWords.filter { $0.lessonID == lesson.id } }
    private var subcategories: [LessonCatalogue] {
        LessonCatalogue.subcategories.filter { lesson.subcategoryIDs.contains($0.id) }
    }

    init(lesson: LessonCatalogue, allWords: [SwedishWord]) {
        self.lesson = lesson
        self.allWords = allWords
        _level = AppStorage(wrappedValue: 1, "lesson.level.\(lesson.id)")
    }

    var body: some View {
        ZStack {
            AppBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("GUIDED TOPIC", systemImage: lesson.iconName)
                            .font(.caption.bold())
                            .tracking(1)
                            .foregroundStyle(lesson.accentColor)
                        Text(lesson.title)
                            .font(.system(size: 32, weight: .bold, design: .serif))
                            .foregroundStyle(CozyTheme.espressoBrown)
                        Text(lesson.subtitle)
                            .font(.body)
                            .foregroundStyle(CozyTheme.mutedCocoa)
                        HStack(spacing: 8) {
                            Label("Level \(max(1, level))", systemImage: "chart.bar.fill")
                            Text("·")
                            Text("\(subcategories.count + 1) lesson units")
                        }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(CozyTheme.forestMoss)
                        .padding(.top, 2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
                    .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 24))
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))

                    VStack(alignment: .leading, spacing: 12) {
                        Text("CORE VOCABULARY")
                            .font(.caption.bold())
                            .tracking(1.1)
                            .foregroundStyle(CozyTheme.warmTerracotta)
                        lessonLink(
                            title: lesson.title,
                            subtitle: "Start with the essential words",
                            lessonID: lesson.id,
                            wordCount: coreWords.count,
                            icon: "sparkles",
                            color: lesson.accentColor
                        )
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("EXPLORE A TOPIC")
                            .font(.caption.bold())
                            .tracking(1.1)
                            .foregroundStyle(CozyTheme.warmTerracotta)
                        ForEach(subcategories) { topic in
                            let words = allWords.filter { $0.lessonID == topic.id }
                            lessonLink(
                                title: topic.title,
                                subtitle: topic.subtitle,
                                lessonID: topic.id,
                                wordCount: words.count,
                                icon: topic.iconName,
                                color: topic.accentColor
                            )
                        }
                    }

                    if lesson.id == "freetime" {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("VERB FORMS")
                                .font(.caption.bold())
                                .tracking(1.1)
                                .foregroundStyle(CozyTheme.warmTerracotta)
                            VerbConjugationTable(verbs: SwedishWord.freeTimeVerbs)
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(lesson.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func lessonLink(
        title: String,
        subtitle: String,
        lessonID: String,
        wordCount: Int,
        icon: String,
        color: Color
    ) -> some View {
        NavigationLink {
            LessonView(
                viewModel: LessonViewModel(
                    words: allWords.filter { $0.lessonID == lessonID },
                    allWords: allWords
                ),
                lessonTitle: title,
                lessonID: lessonID,
                onComplete: { recordLessonCompleted(lessonID: lessonID) }
            )
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 42, height: 42)
                    .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(CozyTheme.espressoBrown)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                    Text("\(max(1, UserDefaults.standard.integer(forKey: "lesson.level.\(lessonID)"))) · \(wordCount) words")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(CozyTheme.forestMoss)
                }
                Spacer()
                Image(systemName: completedIDs.contains(lessonID) ? "checkmark.circle.fill" : "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(completedIDs.contains(lessonID) ? CozyTheme.forestMoss : CozyTheme.mutedCocoa)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CozyTheme.linenCream.opacity(0.9), in: RoundedRectangle(cornerRadius: 19))
                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(CozyTheme.toastedAlmond.opacity(0.55)))
        }
        .buttonStyle(.plain)
    }

    private func recordLessonCompleted(lessonID: String) {
        if let stats = allStats.first {
            stats.recordLessonCompleted(lessonID: lessonID)
        } else {
            let stats = UserStats()
            modelContext.insert(stats)
            stats.recordLessonCompleted(lessonID: lessonID)
        }
    }
}

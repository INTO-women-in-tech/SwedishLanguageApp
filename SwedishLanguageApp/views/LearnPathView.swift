import SwiftUI
import SwiftData
import UIKit

private struct LessonTrack: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let lessons: [LessonCatalogue]

    static var all: [LessonTrack] = [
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
        ),
        LessonTrack(
            id: "living",
            title: "Daily life",
            subtitle: "Weather, home, time & more.",
            lessons: LessonCatalogue.all.filter { ["weather", "shopping", "restaurant", "clothing", "colors", "time", "home"].contains($0.id) }
        ),
        LessonTrack(
            id: "world",
            title: "The world around you",
            subtitle: "Animals, body, work & technology.",
            lessons: LessonCatalogue.all.filter { ["animals", "body", "work", "technology"].contains($0.id) }
        )
    ]
}

struct LearnPathView: View {
    let onAskAgneta: (GrammarTip) -> Void
    @Query private var allWords: [SwedishWord]
    @Query private var allStats: [UserStats]
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var studyTimer: StudyTimerModel
    @State private var showingFlashcards = false
    @State private var showingGrammar = false
    @State private var showingEmojiQuiz = false
    @State private var showingFlashcardSet = false
    @State private var showHeaderTimer = false
    @State private var timerCardSeen = false
    @State private var selectedSetWords: [SwedishWord] = []
    @State private var selectedSetFolderName: String?
    @State private var savedFlashcardSets = Self.loadSavedFlashcardSets()

    init(onAskAgneta: @escaping (GrammarTip) -> Void = { _ in }) {
        self.onAskAgneta = onAskAgneta
    }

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

                        CozyStudyTimerMini(model: studyTimer)
                            .onAppear {
                                timerCardSeen = true
                                showHeaderTimer = false
                            }
                            .onScrollVisibilityChange(threshold: 0.2) { visible in
                                if visible {
                                    timerCardSeen = true
                                    if showHeaderTimer {
                                        withAnimation(.easeInOut(duration: 0.25)) { showHeaderTimer = false }
                                    }
                                } else if timerCardSeen {
                                    if !showHeaderTimer {
                                        withAnimation(.easeInOut(duration: 0.25)) { showHeaderTimer = true }
                                    }
                                }
                            }

                        if !hasCompleteLessonVocabulary {
                            starterVocabularyCard
                        }

                        HStack(spacing: 10) {
                            Button { showingFlashcards = true } label: {
                                LearnShortcut(
                                    title: "Flashcards",
                                    detail: dueWords.isEmpty
                                        ? (bookmarkedWords.isEmpty ? "Create a custom flashcard" : "\(bookmarkedWords.count) saved")
                                        : "\(dueWords.count) saved words ready to review",
                                    symbol: "bookmark.fill",
                                    tint: CozyTheme.honeyAmber
                                )
                            }
                            .buttonStyle(.plain)

                            Button { showingEmojiQuiz = true } label: {
                                LearnShortcut(
                                    title: "Emoji Quiz",
                                    detail: "Guess the Swedish word from an emoji",
                                    symbol: "face.smiling.fill",
                                    tint: CozyTheme.warmTerracotta
                                )
                            }
                            .buttonStyle(.plain)
                        }

                        savedFlashcardSetsSection

                        LearnVerbWheelSection()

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
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)
                .scrollContentBackground(.hidden)
                .background(Color.clear)
                .swipeActionsContainer()
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                HeaderView(title: "Learn") {
                    HStack(spacing: 10) {
                        GrammarHeaderButton { showingGrammar = true }
                        ProfileNavigationButton()
                    }
                }
            }
            .navigationTitle("")
            .toolbar(.hidden, for: .navigationBar)
            .onAppear(perform: reloadSavedFlashcardSets)
            .sheet(isPresented: $showingFlashcards, onDismiss: reloadSavedFlashcardSets) {
                BookmarkedFlashcardsView(words: reviewWords)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showingFlashcardSet, onDismiss: reloadSavedFlashcardSets) {
                BookmarkedFlashcardsView(words: selectedSetWords, folderName: selectedSetFolderName)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showingEmojiQuiz) {
                EmojiQuizView(words: bookmarkedWords.isEmpty ? allWords : bookmarkedWords)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showingGrammar) {
                GrammarTipsView(onAskAgneta: { tip in
                    showingGrammar = false
                    onAskAgneta(tip)
                })
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
        .containerBackground(.clear, for: .navigation)
        .scrollContentBackground(.hidden)
        .background(.clear)
    }

    private var savedFlashcardSetsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("YOUR FLASHCARD SETS")
                        .font(.caption.bold())
                        .tracking(1.1)
                        .foregroundStyle(CozyTheme.warmTerracotta)
                    Text("Pick up where you left off.")
                        .font(.subheadline)
                        .foregroundStyle(CozyTheme.mutedCocoa)
                }
                Spacer()
                Image(systemName: "rectangle.stack.fill")
                    .font(.title3)
                    .foregroundStyle(CozyTheme.forestMoss)
            }

            if savedFlashcardSets.isEmpty {
                Text("Add words from the dictionary to build a flashcard set.")
                    .font(.subheadline)
                    .foregroundStyle(CozyTheme.mutedCocoa)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(CozyTheme.surfaceOutline))
            } else {
                VStack(spacing: 8) {
                    ForEach(savedFlashcardSets.keys.sorted(), id: \.self) { name in
                        let ids = savedFlashcardSets[name, default: []]
                        Button {
                            openFlashcardFolder(named: name)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "rectangle.stack.fill")
                                    .foregroundStyle(CozyTheme.forestMoss)
                                    .frame(width: 40, height: 40)
                                    .background(CozyTheme.forestMoss.opacity(0.10), in: RoundedRectangle(cornerRadius: 12))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(name)
                                        .font(.headline)
                                        .foregroundStyle(CozyTheme.espressoBrown)
                                    Text("\(ids.count) flashcards")
                                        .font(.caption)
                                        .foregroundStyle(CozyTheme.mutedCocoa)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(CozyTheme.mutedCocoa)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 17))
                            .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(CozyTheme.surfaceOutline))
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                deleteFlashcardFolder(named: name)
                            } label: {
                                Image(systemName: "trash")
                                    .font(.system(size: 22, weight: .semibold, design: .default))
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel("Delete folder \(name)")
                        }
                    }
                }
            }
        }
    }

    private func openFlashcardFolder(named name: String) {
        reloadSavedFlashcardSets()
        let ids = Set(savedFlashcardSets[name, default: []])
        let latestWords = (try? modelContext.fetch(FetchDescriptor<SwedishWord>())) ?? allWords
        let wordsByID = Dictionary(uniqueKeysWithValues: latestWords.map { ($0.id.uuidString, $0) })
        selectedSetWords = ids.compactMap { wordsByID[$0] }
        selectedSetFolderName = name
        showingFlashcardSet = !ids.isEmpty
    }

    private func deleteFlashcardFolder(named name: String) {
        let removedIDs = Set(savedFlashcardSets[name, default: []])
        savedFlashcardSets.removeValue(forKey: name)
        let idsStillInFolders = Set(savedFlashcardSets.values.flatMap { $0 })

        for word in allWords where removedIDs.contains(word.id.uuidString)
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
    }

    private static func loadSavedFlashcardSets() -> [String: [String]] {
        guard let data = UserDefaults.standard.data(forKey: "flashcards.savedSets"),
              let sets = try? JSONDecoder().decode([String: [String]].self, from: data) else {
            return [:]
        }
        return sets
    }

    private func reloadSavedFlashcardSets() {
        savedFlashcardSets = Self.loadSavedFlashcardSets()
    }

    private var pathOverview: some View {
        let total = max(rootLessons.count, 1)
        let progress = Double(completedCount) / Double(total)
        let remaining = max(rootLessons.count - completedCount, 0)

        return VStack(alignment: .leading, spacing: 10) {
            Text("YOUR SWEDISH PATH")
                .font(.caption.bold())
                .tracking(1.2)
                .foregroundStyle(CozyTheme.warmTerracotta)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("\(completedCount)/\(rootLessons.count) topics")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CozyTheme.mutedCocoa)
                    Spacer()
                    Text("\(Int((progress * 100).rounded()))%")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(CozyTheme.forestMoss)
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(CozyTheme.warmOat)
                        Capsule()
                            .fill(CozyTheme.forestMoss)
                            .frame(width: max(geo.size.width * progress, progress > 0 ? 10 : 0))
                    }
                }
                .frame(height: 8)

                Text(remaining == 0 ? "All topics complete" : "Next: \(nextLesson.title)")
                    .font(.caption)
                    .foregroundStyle(CozyTheme.warmCharcoal)
                    .lineLimit(1)
            }

            if !allWords.isEmpty {
                NavigationLink {
                    lessonDestination(nextLesson)
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "play.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(CozyTheme.forestMoss, in: Circle())
                        VStack(alignment: .leading, spacing: 1) {
                            Text(completedCount == 0 ? "Start learning" : "Continue from this lesson")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(CozyTheme.espressoBrown)
                            Text("\(nextLesson.title) · Level \(level(for: nextLesson.id))")
                                .font(.caption)
                                .foregroundStyle(CozyTheme.mutedCocoa)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(CozyTheme.forestMoss)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CozyTheme.forestMoss.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(CozyTheme.forestMoss.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(CozyTheme.surfaceOutline))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.05), radius: 14, x: 0, y: 5)
    }

    private var studyTimerCircle: some View {
        CozyStudyTimerMini(model: studyTimer)
    }


private struct CozyStudyTimerMini: View {
    @ObservedObject var model: StudyTimerModel
    @State private var glow = false

    private struct Mode: Identifiable {
        let name: String
        let minutes: Int
        var id: String { name }
    }

    private let modes = [
        Mode(name: "Pomodoro", minutes: 25),
        Mode(name: "Short focus", minutes: 5),
        Mode(name: "Long focus", minutes: 15)
    ]

    var body: some View {
        VStack(spacing: 18) {
            modeSelector

            ZStack {
                Circle()
                    .stroke(CozyTheme.honeyAmber.opacity(0.18), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: model.progress)
                    .stroke(
                        CozyTheme.honeyAmber,
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.3), value: model.progress)
                Text(model.timeString)
                    .font(.system(size: 44, weight: .bold, design: .default))
                    .monospacedDigit()
                    .foregroundStyle(CozyTheme.espressoBrown)
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.25), value: model.remainingSeconds)
            }
            .frame(width: 170, height: 170)

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                model.toggle()
            } label: {
                Text(model.isRunning ? "PAUSE" : "START")
                    .font(.system(size: 14, weight: .bold, design: .default))
                    .tracking(0.8)
                    .foregroundStyle(CozyTheme.forestMoss)
                    .frame(maxWidth: 220)
                    .padding(.vertical, 12)
                    .background(CozyTheme.linenCream.opacity(0.96), in: Capsule())
                    .overlay(Capsule().strokeBorder(CozyTheme.honeyAmber.opacity(0.45), lineWidth: 1))
                    .shadow(color: CozyTheme.espressoBrown.opacity(0.06), radius: 6, x: 0, y: 3)
            }
            .buttonStyle(.plain)
            .scaleEffect(model.isRunning && glow ? 0.985 : 1.0)

            HStack(spacing: 12) {
                utilityButton(systemName: "arrow.counterclockwise", label: "Reset") {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    model.reset()
                }
                utilityButton(systemName: "stop.fill", label: "Stop") {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    model.pause()
                    model.reset()
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(CozyTheme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(CozyTheme.surfaceOutline))
        .shadow(color: CozyTheme.espressoBrown.opacity(0.06), radius: 14, x: 0, y: 6)
        .onAppear { updateGlow() }
        .onChange(of: model.isRunning) { _, _ in updateGlow() }
        .animation(.spring(response: 0.4, dampingFraction: 0.82), value: model.selectedMinutes)
        .animation(.easeInOut(duration: 0.35), value: model.isRunning)
    }

    private var modeSelector: some View {
        HStack(spacing: 4) {
            ForEach(modes) { mode in
                let selected = model.selectedMinutes == mode.minutes
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if model.isRunning { model.pause() }
                    model.selectPreset(mode.minutes)
                } label: {
                    Text(mode.name)
                        .font(.system(size: 12, weight: .semibold, design: .default))
                        .foregroundStyle(selected ? CozyTheme.espressoBrown : Color(uiColor: UIColor { traits in
                            traits.userInterfaceStyle == .dark ? UIColor.white.withAlphaComponent(0.9) : UIColor.black.withAlphaComponent(0.75)
                        }))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(CozyTheme.honeyAmber.opacity(0.18))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(CozyTheme.honeyAmber.opacity(0.45), lineWidth: 1)
                                    )
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(CozyTheme.warmOat.opacity(0.55), in: Capsule())
        .overlay(Capsule().strokeBorder(CozyTheme.surfaceOutline.opacity(0.7)))
    }

    private func utilityButton(systemName: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13, weight: .semibold, design: .default))
                .foregroundStyle(CozyTheme.mutedCocoa)
                .frame(width: 36, height: 36)
                .background(CozyTheme.warmOat.opacity(0.65), in: Circle())
                .overlay(Circle().strokeBorder(CozyTheme.honeyAmber.opacity(0.25)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func updateGlow() {
        if model.isRunning {
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                glow = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.4)) {
                glow = false
            }
        }
    }
}

    private var starterVocabularyCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            Image(systemName: "books.vertical.fill")
                .font(.system(size: 26, weight: .medium, design: .default))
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
            .buttonStyle(.borderedProminent)
            .tint(CozyTheme.forestMoss)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
                    .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 23))
                    
        .overlay(RoundedRectangle(cornerRadius: 23).strokeBorder(CozyTheme.surfaceOutline))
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
                    .font(.system(size: 19, weight: .semibold, design: .default))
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
                    .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 21))
                    
        .overlay(RoundedRectangle(cornerRadius: 21).strokeBorder(CozyTheme.surfaceOutline))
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
                .font(.system(size: 16, weight: .semibold, design: .default))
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
                    .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 17))
                    
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(CozyTheme.surfaceOutline))
    }
}

private struct LearnTrackDetailView: View {
    let lesson: LessonCatalogue
    let allWords: [SwedishWord]

    @Query private var allStats: [UserStats]
    @Environment(\.modelContext) private var modelContext
    @AppStorage private var level: Int
    @State private var showingGrammar = false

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
                            .font(.system(size: 32, weight: .bold, design: .default))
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
                    .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 24))
                    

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
                    .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) {
            HeaderView(title: lesson.title) {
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
                    .font(.system(size: 17, weight: .semibold, design: .default))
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
                    .background(CozyTheme.linenCream, in: RoundedRectangle(cornerRadius: 19))
                    
            .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(CozyTheme.surfaceOutline))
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

// MARK: - GRAMMAR HEADER BUTTON

struct GrammarHeaderButton: View {
    let action: () -> Void

    private var pillGreen: Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.24, green: 0.38, blue: 0.29, alpha: 1)
                : UIColor(red: 0.32, green: 0.44, blue: 0.34, alpha: 1)
        })
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: "text.book.closed.fill")
                .font(.system(size: 18, weight: .semibold, design: .default))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(pillGreen, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.10)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open grammar")
        .accessibilityHint("Shows grammar quick guides")
    }
}

import SwiftUI
import SwiftData

// IMPORTANT: This file tells the phone which data to load and which screen to show first.

@main
struct SwedishLanguageApp: App {
    
    // This is the 'Brain' that stores your words and progress.
    var sharedModelContainer: ModelContainer = {
        // If you get an error on the lines below, it means the files
        // SwedishWord, UserStats, or StudyTheme are not checked
        // in 'Target Membership' in the right-hand sidebar!
        let schema = Schema([
            SwedishWord.self,
            UserStats.self,
            StudyTheme.self,
            RoomStickerPlacement.self
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .fontDesign(.default)
                .task {
                    AppTranslationService.startMonitoring()
                    do {
                        try LessonThemeLoader.shared.load()
                        let context = sharedModelContainer.mainContext
                        Self.seedStarterVocabulary(in: context)
                        try context.save()
                        try LessonThemeLoader.shared.seedMissingWords(in: context)
                    } catch {
                        NSLog("Failed to load lesson themes: \(error)")
                    }
                }
        }
        // This connects the 'Brain' to the entire app.
        .modelContainer(sharedModelContainer)
    }

    /// Seeds the built-in vocabulary on first launch and repairs lesson IDs for
    /// words that were saved before the JSON catalogue existed.
    @MainActor
    private static func seedStarterVocabulary(in context: ModelContext) {
        let locale = Locale(identifier: "sv_SE")
        guard let existing = try? context.fetch(FetchDescriptor<SwedishWord>()) else { return }
        var wordsByText = Dictionary(grouping: existing) {
            $0.text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        }

        for word in SwedishWord.seedAll() {
            let key = word.text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
            if let match = wordsByText[key]?.first {
                if match.lessonID != word.lessonID {
                    match.lessonID = word.lessonID
                }
            } else {
                context.insert(word)
                wordsByText[key] = [word]
            }
        }
    }
}

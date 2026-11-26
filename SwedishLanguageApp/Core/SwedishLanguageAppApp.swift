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
            StudyTheme.self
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
            // This is the first screen the user sees.
            // It must be the MainTabView we built in AppViews.swift
            MainTabView()
        }
        // This connects the 'Brain' to the entire app.
        .modelContainer(sharedModelContainer)
    }
}

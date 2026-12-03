import Foundation
import SwiftData

/// Loads lesson theme definitions and starter word packs from the bundled JSON file.
/// Seeds missing themes into SwiftData on first launch so lessons generate immediately.
@MainActor
final class LessonThemeLoader {
    static let shared = LessonThemeLoader()

    private init() {}

    /// The decoded lesson catalogue from JSON.
    fileprivate var lessons: [LessonCatalogueEntry] = []

    /// Starter words keyed by themeID.
    fileprivate var starterWords: [String: [StarterWordEntry]] = [:]

    /// Decode the bundled JSON file if it has not been loaded yet.
    /// This keeps the catalogue populated even if a view renders before app bootstrap.
    func loadIfNeeded() {
        guard lessons.isEmpty else { return }
        do {
            try load()
        } catch {
            NSLog("Failed to load lesson themes: %@", error.localizedDescription)
        }
    }

    /// Decode the bundled JSON file.
    func load() throws {
        guard let url = Bundle.main.url(forResource: "LessonThemes", withExtension: "json") else {
            throw LessonThemeLoaderError.fileNotFound
        }
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode(LessonThemesFile.self, from: data)
        self.lessons = decoded.lessons
        self.starterWords = Dictionary(uniqueKeysWithValues: decoded.starterWords.map { ($0.key, $0.value) })
    }

    /// Seed starter words for any theme that has zero words in SwiftData.
    func seedMissingWords(in modelContext: ModelContext) throws {
        guard !starterWords.isEmpty else { return }

        let descriptor = FetchDescriptor<SwedishWord>()
        let existing = try modelContext.fetch(descriptor)
        let existingThemeIDs = Set(existing.map { $0.lessonID })

        for (themeID, words) in starterWords {
            guard !existingThemeIDs.contains(themeID) else { continue }

            for word in words {
                let newWord = SwedishWord(
                    text: word.text,
                    translation: word.translation,
                    phoneticGuide: word.phoneticGuide,
                    audioFileName: "",
                    lessonID: themeID,
                    nextReviewDate: Date(),
                    difficultyScore: word.difficultyScore,
                    isBookmarked: false
                )
                modelContext.insert(newWord)
            }
        }

        try? modelContext.save()
    }

    /// Convert JSON lesson entries to the app's `LessonCatalogue` model.
    func toLessonCatalogues() -> [LessonCatalogue] {
        loadIfNeeded()
        return lessons.map { entry in
            LessonCatalogue(
                id: entry.id,
                title: entry.title,
                subtitle: entry.subtitle,
                iconName: entry.iconName,
                accentColor: CozyTheme.color(from: entry.accentColor),
                subcategoryIDs: entry.subcategoryIDs
            )
        }
    }
}

/// Raw JSON structures.
fileprivate struct LessonThemesFile: Codable {
    let version: Int
    let lessons: [LessonCatalogueEntry]
    let starterWords: [String: [StarterWordEntry]]
}

fileprivate struct LessonCatalogueEntry: Codable {
    let id: String
    let title: String
    let subtitle: String
    let iconName: String
    let accentColor: String
    let subcategoryIDs: [String]
}

fileprivate struct StarterWordEntry: Codable {
    let text: String
    let translation: String
    let phoneticGuide: String
    let difficultyScore: Double
}

enum LessonThemeLoaderError: LocalizedError {
    case fileNotFound
    case decodeFailed

    var errorDescription: String? {
        switch self {
        case .fileNotFound: return "LessonThemes.json not found in bundle."
        case .decodeFailed: return "Failed to decode LessonThemes.json."
        }
    }
}

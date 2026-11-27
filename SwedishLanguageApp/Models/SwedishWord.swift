import Foundation
import SwiftData
import UIKit


@Model
final class SwedishWord {
    @Attribute(.unique) var id: UUID
    var text: String           // Swedish word
    var translation: String    // English translation
    var phoneticGuide: String  // Pronunciation hint
    var audioFileName: String
    var lessonID: String       // Groups word into a lesson, e.g. "greetings"
    var nextReviewDate: Date
    var difficultyScore: Double
    var isBookmarked: Bool     // Whether the user has bookmarked this word for flashcards

    func toggleBookmark() {
        isBookmarked.toggle()
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    init(
        text: String,
        translation: String,
        phoneticGuide: String,
        audioFileName: String,
        lessonID: String = "misc",
        nextReviewDate: Date = Date(),
        difficultyScore: Double = 0.5,
        isBookmarked: Bool = false
    ) {
        self.id = UUID()
        self.text = text
        self.translation = translation
        self.phoneticGuide = phoneticGuide
        self.audioFileName = audioFileName
        self.lessonID = lessonID
        self.nextReviewDate = nextReviewDate
        self.difficultyScore = difficultyScore
        self.isBookmarked = isBookmarked
    }
}

import Foundation
import SwiftData

@Model
final class UserStats {
    @Attribute(.unique) var id: UUID
    var currentStreak: Int = 0
    var totalXP: Int = 0
    var currentLevel: Int = 1
    var lastActiveDate: Date = Date.distantPast  // last day a lesson was completed
    var unlockedFurniture: [String] = []
    var roomAestheticScore: Double = 0.0
    /// Set of lesson IDs the user has completed at least once
    var completedLessonIDs: [String] = []

    init() {
        self.id = UUID()
    }

    /// Call this whenever the user finishes a lesson.
    /// Increments the streak if a lesson hasn't been completed yet today,
    /// resets it to 1 if they missed yesterday.
    func recordLessonCompleted(lessonID: String? = nil) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let lastDay = calendar.startOfDay(for: lastActiveDate)

        if calendar.isDateInToday(lastActiveDate) {
            // Already logged today — streak stays the same
        } else if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
                  lastDay == yesterday {
            // Completed yesterday — extend streak
            currentStreak += 1
        } else {
            // Missed a day (or first time) — start fresh
            currentStreak = 1
        }
        lastActiveDate = Date()
        totalXP += 10

        // Track completed lesson ID if provided
        if let id = lessonID, !completedLessonIDs.contains(id) {
            completedLessonIDs.append(id)
            let stickerCount = unlockedFurniture.filter { $0.hasPrefix("sticker-") }.count
            unlockedFurniture.append("sticker-\(stickerCount + 1)")
        }
    }
}

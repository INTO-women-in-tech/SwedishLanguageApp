import Foundation
import SwiftData

@Model
final class StudyTheme {
    @Attribute(.unique) var id: UUID
    var name: String
    var colorHex: String
    var iconName: String
    @Relationship(deleteRule: .cascade) var words: [SwedishWord] = []

    init(name: String, colorHex: String, iconName: String) {
        self.id = UUID()
        self.name = name
        self.colorHex = colorHex
        self.iconName = iconName
    }
}

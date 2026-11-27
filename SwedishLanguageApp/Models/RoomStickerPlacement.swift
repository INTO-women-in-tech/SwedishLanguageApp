import Foundation
import SwiftData

@Model
final class RoomStickerPlacement: Identifiable {
    @Attribute(.unique) var id: UUID
    var roomID: String
    var stickerID: String
    var x: Double
    var y: Double
    var scale: Double = 1.0
    var rotation: Double = 0.0
    var isFlipped: Bool = false

    init(
        id: UUID = UUID(),
        roomID: String,
        stickerID: String,
        x: Double,
        y: Double,
        scale: Double = 1.0,
        rotation: Double = 0.0,
        isFlipped: Bool = false
    ) {
        self.id = id
        self.roomID = roomID
        self.stickerID = stickerID
        self.x = x
        self.y = y
        self.scale = scale
        self.rotation = rotation
        self.isFlipped = isFlipped
    }
}

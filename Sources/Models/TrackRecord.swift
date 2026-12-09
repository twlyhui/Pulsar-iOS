import Foundation
import SwiftData

@Model
final class TrackRecord {
    @Attribute(.unique) var id: UUID
    var title: String
    var artist: String
    var album: String
    var duration: Double
    var fileName: String
    var dateAdded: Date
    init(id: UUID = UUID(), title: String, artist: String = "Unknown Artist",
         album: String = "Unknown Album", duration: Double = 0,
         fileName: String, dateAdded: Date = .now) {
        self.id = id; self.title = title; self.artist = artist
        self.album = album; self.duration = duration
        self.fileName = fileName; self.dateAdded = dateAdded
    }
}
@Model
final class PlaylistRecord {
    @Attribute(.unique) var id: UUID
    var name: String
    var trackIDs: [UUID]
    var isSmart: Bool
    init(id: UUID = UUID(), name: String, trackIDs: [UUID] = [], isSmart: Bool = false) {
        self.id = id; self.name = name; self.trackIDs = trackIDs; self.isSmart = isSmart
    }
}

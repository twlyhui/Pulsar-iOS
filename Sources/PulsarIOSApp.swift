import SwiftUI
import SwiftData

@main
struct PulsarIOSApp: App {
    @StateObject private var library = MusicLibrary()
    @StateObject private var player = AudioPlayerService()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(library)
                .environmentObject(player)
                .preferredColorScheme(.dark)
        }
        .modelContainer(for: [TrackRecord.self, PlaylistRecord.self])
    }
}

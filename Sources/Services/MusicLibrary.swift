import Foundation
import SwiftData
import AVFoundation
import UniformTypeIdentifiers

@MainActor
final class MusicLibrary: ObservableObject {
    @Published var importError: String?
    @Published var isImporting = false

    /// Copies a Files-provider URL into the app sandbox before reading metadata.
    /// The security-scoped URL is only used while the copy is performed.
    func importAudio(url: URL, context: ModelContext) async {
        let hasAccess = url.startAccessingSecurityScopedResource()
        defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }

        do {
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let ext = url.pathExtension.isEmpty ? "audio" : url.pathExtension
            let safeName = "\(UUID().uuidString).\(ext)"
            let destination = documents.appendingPathComponent(safeName)
            try FileManager.default.copyItem(at: url, to: destination)

            let asset = AVURLAsset(url: destination)
            let duration = (try? await asset.load(.duration).seconds) ?? 0
            let metadata = (try? await asset.load(.commonMetadata)) ?? []
            let title = await metadataValue(.commonKeyTitle, in: metadata)
            let artist = await metadataValue(.commonKeyArtist, in: metadata)
            let album = await metadataValue(.commonKeyAlbumName, in: metadata)

            let record = TrackRecord(
                title: nonEmpty(title) ?? url.deletingPathExtension().lastPathComponent,
                artist: nonEmpty(artist) ?? "Unknown Artist",
                album: nonEmpty(album) ?? "Unknown Album",
                duration: duration.isFinite ? max(0, duration) : 0,
                fileName: safeName
            )
            context.insert(record)
            try context.save()
            importError = nil
        } catch {
            importError = "无法导入 \(url.lastPathComponent)：\(error.localizedDescription)"
        }
    }

    func delete(_ track: TrackRecord, context: ModelContext) {
        let fileURL = fileURL(for: track)
        do {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                try FileManager.default.removeItem(at: fileURL)
            }
            context.delete(track)
            try context.save()
        } catch {
            importError = "删除失败：\(error.localizedDescription)"
        }
    }

    func fileURL(for track: TrackRecord) -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(track.fileName)
    }

    private func metadataValue(_ key: AVMetadataKey, in items: [AVMetadataItem]) async -> String? {
        guard let item = items.first(where: { $0.commonKey == key }) else { return nil }
        return try? await item.load(.stringValue)
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        return value
    }
}

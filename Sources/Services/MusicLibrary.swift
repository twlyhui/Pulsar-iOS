
import Foundation
import Combine
import SwiftData
import AVFoundation

@MainActor
final class MusicLibrary: ObservableObject {

    // MARK: - Published Properties

    @Published var importError: String?
    @Published var isImporting = false

    // MARK: - Import Audio

    /// 将外部音频文件复制到应用沙盒，并读取音乐元数据。
    func importAudio(
        url: URL,
        context: ModelContext
    ) async {

        guard !isImporting else { return }

        isImporting = true
        defer {
            isImporting = false
        }

        let hasAccess = url.startAccessingSecurityScopedResource()
        defer {
            if hasAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        var copiedFileURL: URL?
        var insertedRecord: TrackRecord?

        do {
            // 获取应用 Documents 目录
            let documentsDirectory = FileManager.default.urls(
                for: .documentDirectory,
                in: .userDomainMask
            )[0]

            // 生成唯一文件名
            let fileExtension = url.pathExtension.isEmpty
                ? "audio"
                : url.pathExtension

            let safeFileName = "\(UUID().uuidString).\(fileExtension)"

            let destinationURL = documentsDirectory.appendingPathComponent(
                safeFileName
            )

            // 复制音频文件到应用沙盒
            try FileManager.default.copyItem(
                at: url,
                to: destinationURL
            )

            copiedFileURL = destinationURL

            // 读取音频元数据
            let asset = AVURLAsset(url: destinationURL)

            let loadedDuration = try? await asset.load(.duration)
            let durationValue = loadedDuration?.seconds ?? 0

            let metadata = (try? await asset.load(.commonMetadata)) ?? []

            let title = await metadataValue(
                .commonKeyTitle,
                in: metadata
            )

            let artist = await metadataValue(
                .commonKeyArtist,
                in: metadata
            )

            let album = await metadataValue(
                .commonKeyAlbumName,
                in: metadata
            )

            // 创建歌曲记录
            let record = TrackRecord(
                title: nonEmpty(title)
                    ?? url.deletingPathExtension().lastPathComponent,

                artist: nonEmpty(artist)
                    ?? "Unknown Artist",

                album: nonEmpty(album)
                    ?? "Unknown Album",

                duration: durationValue.isFinite
                    ? max(0, durationValue)
                    : 0,

                fileName: safeFileName
            )

            insertedRecord = record

            // 保存到 SwiftData
            context.insert(record)
            try context.save()

            importError = nil

        } catch {

            // 导入失败时清理数据库记录
            if let insertedRecord {
                context.delete(insertedRecord)
                try? context.save()
            }

            // 清理已经复制的文件
            if let copiedFileURL {
                try? FileManager.default.removeItem(
                    at: copiedFileURL
                )
            }

            importError = """
            无法导入 \(url.lastPathComponent)：
            \(error.localizedDescription)
            """
        }
    }

    // MARK: - Delete Track

    /// 从音乐库删除歌曲，并清理对应的本地文件。
    func delete(
        _ track: TrackRecord,
        context: ModelContext
    ) {

        let audioFileURL = fileURL(for: track)

        do {
            // 先删除数据库记录
            context.delete(track)
            try context.save()

            // 数据库保存成功后，再清理本地文件
            if FileManager.default.fileExists(
                atPath: audioFileURL.path
            ) {
                do {
                    try FileManager.default.removeItem(
                        at: audioFileURL
                    )
                } catch {
                    importError = """
                    歌曲已从音乐库删除，但本地文件清理失败：
                    \(error.localizedDescription)
                    """
                    return
                }
            }

            importError = nil

        } catch {
            importError = """
            删除歌曲失败：
            \(error.localizedDescription)
            """
        }
    }

    // MARK: - File URL

    /// 获取歌曲在应用 Documents 目录中的完整路径。
    func fileURL(for track: TrackRecord) -> URL {

        let documentsDirectory = FileManager.default.urls(
            for: .documentDirectory,
            in: .userDomainMask
        )[0]

        return documentsDirectory.appendingPathComponent(
            track.fileName
        )
    }

    // MARK: - Metadata

    /// 读取指定的音乐元数据。
    private func metadataValue(
        _ key: AVMetadataKey,
        in items: [AVMetadataItem]
    ) async -> String? {

        guard let item = items.first(
            where: { $0.commonKey == key }
        ) else {
            return nil
        }

        return try? await item.load(.stringValue)
    }

    // MARK: - String Helpers

    /// 去除空白字符，并过滤空字符串。
    private func nonEmpty(
        _ value: String?
    ) -> String? {

        guard let trimmedValue = value?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmedValue.isEmpty else {
            return nil
        }

        return trimmedValue
    }
}

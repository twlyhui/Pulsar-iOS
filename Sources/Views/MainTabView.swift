
import SwiftUI
import SwiftData
import UniformTypeIdentifiers

// MARK: - Main Tab View

struct MainTabView: View {
    @EnvironmentObject private var library: MusicLibrary
    @EnvironmentObject private var player: AudioPlayerService

    @Query(sort: \TrackRecord.dateAdded, order: .reverse)
    private var tracks: [TrackRecord]

    var body: some View {
        tabContent
            .safeAreaInset(edge: .bottom, spacing: 0) {
                miniPlayer
            }
            .alert(
                "导入提示",
                isPresented: importAlertBinding
            ) {
                Button("好", role: .cancel) {
                    library.importError = nil
                }
            } message: {
                Text(library.importError ?? "")
            }
    }

    private var tabContent: some View {
        TabView {
            libraryTab
            albumsTab
            artistsTab
            queueTab
            settingsTab
        }
    }

    private var libraryTab: some View {
        LibraryView(tracks: tracks)
            .tabItem {
                Label("歌曲", systemImage: "music.note.list")
            }
    }

    private var albumsTab: some View {
        AlbumsView(tracks: tracks)
            .tabItem {
                Label("专辑", systemImage: "square.stack")
            }
    }

    private var artistsTab: some View {
        ArtistsView(tracks: tracks)
            .tabItem {
                Label("艺术家", systemImage: "person.2")
            }
    }

    private var queueTab: some View {
        QueueView()
            .tabItem {
                Label(
                    "播放队列",
                    systemImage: "text.line.first.and.arrowtriangle.forward"
                )
            }
    }

    private var settingsTab: some View {
        SettingsView()
            .tabItem {
                Label("设置", systemImage: "gearshape")
            }
    }

    @ViewBuilder
    private var miniPlayer: some View {
        if let track = player.currentTrack {
            MiniPlayer(track: track)
                .padding(.horizontal, 10)
                .padding(.bottom, 4)
        }
    }

    private var importAlertBinding: Binding<Bool> {
        Binding(
            get: {
                library.importError != nil
            },
            set: { isPresented in
                if !isPresented {
                    library.importError = nil
                }
            }
        )
    }
}

// MARK: - Library View

struct LibraryView: View {
    let tracks: [TrackRecord]

    @EnvironmentObject private var library: MusicLibrary
    @EnvironmentObject private var player: AudioPlayerService
    @Environment(\.modelContext) private var modelContext

    @State private var importing = false
    @State private var searchText = ""

    private var filteredTracks: [TrackRecord] {
        guard !searchText.isEmpty else {
            return tracks
        }

        return tracks.filter { track in
            track.title.localizedCaseInsensitiveContains(searchText) ||
            track.artist.localizedCaseInsensitiveContains(searchText) ||
            track.album.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            libraryContent
                .navigationTitle("Pulsar")
                .searchable(
                    text: $searchText,
                    prompt: "搜索歌曲、艺术家或专辑"
                )
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        importButton
                    }
                }
                .fileImporter(
                    isPresented: $importing,
                    allowedContentTypes: [.item],
                    allowsMultipleSelection: false
                ) { result in
                    handleImport(result)
                }
        }
    }

    @ViewBuilder
    private var libraryContent: some View {
        if filteredTracks.isEmpty {
            emptyLibraryView
        } else {
            trackList
        }
    }

    private var emptyLibraryView: some View {
        ContentUnavailableView(
            searchText.isEmpty ? "音乐库为空" : "没有匹配的歌曲",
            systemImage: "music.note",
            description: Text(
                searchText.isEmpty
                ? "点右上角 + 从“文件”导入音乐。"
                : "试试其他歌曲、艺术家或专辑名称。"
            )
        )
    }

    private var trackList: some View {
        List {
            Section {
                ForEach(filteredTracks) { track in
                    trackRow(track)
                }
            } header: {
                Text("所有歌曲 · \(filteredTracks.count)")
            }
        }
        .listStyle(.plain)
    }

    private func trackRow(_ track: TrackRecord) -> some View {
        TrackRow(
            track: track,
            isCurrent: player.currentTrack?.id == track.id
        ) {
            player.play(
                track,
                from: tracks,
                using: library
            )
        }
        .swipeActions {
            Button(role: .destructive) {
                library.delete(
                    track,
                    context: modelContext
                )
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private var importButton: some View {
        Button {
            importing = true
        } label: {
            Image(systemName: "plus")
        }
        .accessibilityLabel("导入音乐")
    }

    // 允许选择任意文件，再检查文件扩展名
    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else {
                library.importError = "没有选择文件。"
                return
            }

            let supportedExtensions = [
                "mp3",
                "m4a",
                "aac",
                "wav",
                "flac",
                "aiff",
                "aif"
            ]

            guard supportedExtensions.contains(
                url.pathExtension.lowercased()
            ) else {
                library.importError = "暂不支持这种音乐文件格式。"
                return
            }

            Task { @MainActor in
                await library.importAudio(
                    url: url,
                    context: modelContext
                )
            }

        case .failure(let error):
            library.importError =
                "文件选择失败：\(error.localizedDescription)"
        }
    }
}

// MARK: - Albums View

struct AlbumsView: View {
    let tracks: [TrackRecord]

    private var albums: [String: [TrackRecord]] {
        Dictionary(grouping: tracks, by: \.album)
    }

    var body: some View {
        NavigationStack {
            List(albums.keys.sorted(), id: \.self) { album in
                albumRow(album)
            }
            .overlay {
                if tracks.isEmpty {
                    ContentUnavailableView(
                        "暂无专辑",
                        systemImage: "square.stack",
                        description: Text(
                            "导入带有专辑信息的音乐文件后会自动整理。"
                        )
                    )
                }
            }
            .navigationTitle("专辑")
        }
    }

    private func albumRow(_ album: String) -> some View {
        let albumTracks = albums[album] ?? []
        let artist = albumTracks.first?.artist ?? "Unknown Artist"

        return VStack(alignment: .leading, spacing: 4) {
            Text(album)
                .font(.headline)

            Text("\(artist) · \(albumTracks.count) 首")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Artists View

struct ArtistsView: View {
    let tracks: [TrackRecord]

    private var artists: [String: [TrackRecord]] {
        Dictionary(grouping: tracks, by: \.artist)
    }

    var body: some View {
        NavigationStack {
            List(artists.keys.sorted(), id: \.self) { artist in
                artistRow(artist)
            }
            .overlay {
                if tracks.isEmpty {
                    ContentUnavailableView(
                        "暂无艺术家",
                        systemImage: "person.2",
                        description: Text(
                            "导入音乐后会按艺术家自动整理。"
                        )
                    )
                }
            }
            .navigationTitle("艺术家")
        }
    }

    private func artistRow(_ artist: String) -> some View {
        let count = artists[artist]?.count ?? 0

        return VStack(alignment: .leading, spacing: 4) {
            Text(artist)
                .font(.headline)

            Text("\(count) 首歌曲")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Queue View

struct QueueView: View {
    @EnvironmentObject private var player: AudioPlayerService
    @EnvironmentObject private var library: MusicLibrary

    var body: some View {
        NavigationStack {
            queueList
                .overlay {
                    if player.queue.isEmpty {
                        ContentUnavailableView(
                            "队列为空",
                            systemImage: "text.line.first.and.arrowtriangle.forward",
                            description: Text(
                                "从歌曲列表点选一首歌开始播放。"
                            )
                        )
                    }
                }
                .navigationTitle("播放队列")
        }
    }

    private var queueList: some View {
        List {
            ForEach(player.queue.indices, id: \.self) { index in
                queueRow(at: index)
            }
        }
    }

    private func queueRow(at index: Int) -> some View {
        let track = player.queue[index]

        return Button {
            player.playQueue(
                player.queue,
                startAt: index,
                using: library
            )
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .foregroundStyle(.primary)

                    Text(track.artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if player.currentIndex == index {
                    Image(systemName: "speaker.wave.2.fill")
                        .foregroundStyle(Color.accentColor)
                }
            }
        }
    }
}

// MARK: - Track Row

struct TrackRow: View {
    let track: TrackRecord
    let isCurrent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                artwork

                trackInformation

                Spacer(minLength: 4)

                Text(track.duration.formattedDuration)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
            .padding(.vertical, 3)
        }
        .buttonStyle(.plain)
    }

    private var artwork: some View {
        RoundedRectangle(cornerRadius: 8)
            .fill(.quaternary)
            .frame(width: 42, height: 42)
            .overlay {
                Image(
                    systemName: isCurrent
                    ? "waveform"
                    : "music.note"
                )
                .foregroundStyle(
                    isCurrent
                    ? Color.accentColor
                    : Color.secondary
                )
            }
    }

    private var trackInformation: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(track.title)
                .foregroundStyle(.primary)
                .lineLimit(1)

            Text("\(track.artist) · \(track.album)")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

// MARK: - Settings View

struct SettingsView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("播放") {
                    Label(
                        "支持锁屏播放信息与耳机控制",
                        systemImage: "lock.iphone"
                    )

                    Label(
                        "支持后台音频会话",
                        systemImage: "waveform"
                    )

                    Label(
                        "均衡器界面与音频链路仍在开发",
                        systemImage: "slider.horizontal.3"
                    )
                }

                Section("兼容性") {
                    LabeledContent(
                        "最低系统版本",
                        value: "iOS 18.0"
                    )

                    LabeledContent(
                        "平台",
                        value: "iPhone"
                    )
                }

                Section("关于") {
                    Text(
                        "Pulsar iOS 是独立的原生重写工程，不包含原 Android APK 的代码或二进制库。"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
        }
    }
}

// MARK: - Mini Player

struct MiniPlayer: View {
    let track: TrackRecord

    @EnvironmentObject private var player: AudioPlayerService
    @EnvironmentObject private var library: MusicLibrary

    @State private var showingPlayer = false

    var body: some View {
        VStack(spacing: 8) {
            playerControls

            progressSlider

            timeLabels
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            .regularMaterial,
            in: RoundedRectangle(cornerRadius: 14)
        )
        .sheet(isPresented: $showingPlayer) {
            NowPlayingView(track: track)
        }
    }

    private var playerControls: some View {
        HStack(spacing: 10) {
            Image(systemName: "waveform")
                .frame(width: 38, height: 38)
                .background(
                    .quaternary,
                    in: RoundedRectangle(cornerRadius: 8)
                )

            Button {
                showingPlayer = true
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(track.title)
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .foregroundStyle(.primary)

                    Text(track.artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                player.playPrevious(using: library)
            } label: {
                Image(systemName: "backward.end.fill")
            }

            Button {
                player.toggle()
            } label: {
                Image(
                    systemName: player.isPlaying
                    ? "pause.fill"
                    : "play.fill"
                )
                .font(.title3)
            }

            Button {
                player.playNext(using: library)
            } label: {
                Image(systemName: "forward.end.fill")
            }
        }
    }

    private var progressSlider: some View {
        Slider(
            value: Binding(
                get: { player.currentTime },
                set: { player.seek(to: $0) }
            ),
            in: 0...max(player.duration, 1)
        )
        .tint(.accentColor)
    }

    private var timeLabels: some View {
        HStack {
            Text(player.currentTime.formattedDuration)

            Spacer()

            Text(player.duration.formattedDuration)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .monospacedDigit()
    }
}

// MARK: - Now Playing View

struct NowPlayingView: View {
    let track: TrackRecord

    @EnvironmentObject private var player: AudioPlayerService
    @EnvironmentObject private var library: MusicLibrary
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 28) {
                Spacer()

                artwork

                trackInformation

                playbackProgress

                playbackControls

                Spacer()
            }
            .padding(.vertical, 20)
            .navigationTitle("正在播放")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var artwork: some View {
        RoundedRectangle(cornerRadius: 28)
            .fill(.quaternary)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Image(systemName: "waveform")
                    .font(.system(size: 76))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
    }

    private var trackInformation: some View {
        VStack(spacing: 6) {
            Text(player.currentTrack?.title ?? track.title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            Text(player.currentTrack?.artist ?? track.artist)
                .foregroundStyle(.secondary)
        }
    }

    private var playbackProgress: some View {
        VStack(spacing: 4) {
            Slider(
                value: Binding(
                    get: { player.currentTime },
                    set: { player.seek(to: $0) }
                ),
                in: 0...max(player.duration, 1)
            )

            HStack {
                Text(player.currentTime.formattedDuration)

                Spacer()

                Text(player.duration.formattedDuration)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()
        }
        .padding(.horizontal, 24)
    }

    private var playbackControls: some View {
        HStack(spacing: 42) {
            Button {
                player.playPrevious(using: library)
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
            }

            Button {
                player.toggle()
            } label: {
                Image(
                    systemName: player.isPlaying
                    ? "pause.circle.fill"
                    : "play.circle.fill"
                )
                .font(.system(size: 64))
            }

            Button {
                player.playNext(using: library)
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
            }
        }
    }
}

// MARK: - Duration Formatting

private extension Double {
    var formattedDuration: String {
        guard isFinite, self >= 0 else {
            return "0:00"
        }

        let total = Int(self)

        return String(
            format: "%d:%02d",
            total / 60,
            total % 60
        )
    }
}

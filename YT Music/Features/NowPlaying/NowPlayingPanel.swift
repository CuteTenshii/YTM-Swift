//
//  NowPlayingPanel.swift
//  YT Music
//
//  Right-hand inspector: queue, lyrics, related, and comments.
//

import SwiftUI

enum NowPlayingPanelTab: String, CaseIterable, Identifiable {
    case queue, lyrics, details, related, comments

    var id: Self { self }
    var title: LocalizedStringKey {
        switch self {
        case .queue:    "nowplaying.tab.queue"
        case .lyrics:   "nowplaying.tab.lyrics"
        case .details:  "nowplaying.tab.details"
        case .related:  "nowplaying.tab.related"
        case .comments: "nowplaying.tab.comments"
        }
    }
    var icon: String {
        switch self {
        case .queue:    "list.bullet"
        case .lyrics:   "music.mic"
        case .details:  "info.circle"
        case .related:  "square.stack"
        case .comments: "text.bubble"
        }
    }
}

struct NowPlayingPanelView: View {
    let player: PlayerState
    @Binding var tab: NowPlayingPanelTab
    let navigate: (EntityDestination) -> Void
    let comments: CommentsViewModel

    @State private var visitedTabs: Set<NowPlayingPanelTab> = []

    private var availableTabs: [NowPlayingPanelTab] {
        NowPlayingPanelTab.allCases.filter { candidate in
            switch candidate {
            case .comments: !comments.isUnavailable
            case .lyrics:   !player.isEpisode
            case .details:  player.isEpisode
            default:        true
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                ForEach(availableTabs) { tab in
                    Text(tab.title).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(12)

            Divider()

            ZStack {
                ForEach(NowPlayingPanelTab.allCases) { candidate in
                    if visitedTabs.contains(candidate) {
                        content(for: candidate)
                            .opacity(tab == candidate ? 1 : 0)
                            .allowsHitTesting(tab == candidate)
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .inspectorColumnWidth(min: 280, ideal: 320, max: 440)
        .task(id: tab) { visitedTabs.insert(tab) }
        .task(id: player.nowPlaying?.videoId) {
            await comments.load(videoId: player.nowPlaying?.videoId)
        }
        .onChange(of: comments.isUnavailable) { _, unavailable in
            if unavailable, tab == .comments { tab = .queue }
        }
        .onChange(of: player.isEpisode) { _, isEpisode in
            if isEpisode, tab == .lyrics { tab = .details }
            if !isEpisode, tab == .details { tab = .lyrics }
        }
    }

    @ViewBuilder
    private func content(for tab: NowPlayingPanelTab) -> some View {
        switch tab {
        case .queue:
            QueueListView(player: player)
        case .lyrics:
            LyricsView(player: player,
                       videoId: player.nowPlaying?.videoId,
                       title: player.nowPlaying?.title ?? "",
                       artist: player.nowPlayingArtist,
                       album: player.nowPlaying?.album ?? "",
                       duration: player.duration > 0 ? player.duration : nil)
        case .details:
            EpisodeDetailsView(videoId: player.nowPlaying?.videoId, navigate: navigate)
        case .related:
            RelatedView(videoId: player.nowPlaying?.videoId,
                        title: player.nowPlaying?.title ?? "",
                        artist: player.nowPlayingArtist,
                        album: player.nowPlaying?.album ?? "",
                        duration: player.duration > 0 ? player.duration : nil,
                        player: player,
                        navigate: navigate)
        case .comments:
            CommentsView(videoId: player.nowPlaying?.videoId, model: comments)
        }
    }
}

// MARK: - Queue

private struct QueueListView: View {
    let player: PlayerState
    @FocusState private var focusedTrack: Track.ID?

    var body: some View {
        if player.queue.isEmpty {
            ContentUnavailableView(
                "nowplaying.queue.empty.title",
                systemImage: "music.note.list",
                description: Text("nowplaying.queue.empty.description")
            )
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if let source = player.queueSource {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("nowplaying.queue.playing_from")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(source)
                            .font(.headline)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                }
                ScrollViewReader { proxy in
                    queueList
                        .rowArrowNavigation($focusedTrack, ids: player.queue.map(\.id), proxy: proxy)
                }
            }
        }
    }

    private var queueList: some View {
        List {
            ForEach(Array(player.queue.enumerated()), id: \.element.id) { index, track in
                QueueRow(track: track, isCurrent: index == player.currentIndex)
                    .contentShape(.rect)
                    .onTapGesture { player.playQueueItem(at: index) }
                    .playableRow { player.playQueueItem(at: index) }
                    .focused($focusedTrack, equals: track.id)
                    .musicContextMenu(
                        title: track.title,
                        subtitle: track.subtitle,
                        thumbnailURL: track.thumbnailURL,
                        videoId: track.videoId,
                        playlistId: nil,
                        browseId: nil,
                        artists: track.artists,
                        albumLink: track.albumLink,
                        likeStatus: track.likeStatus
                    ) {
                        Divider()
                        Button(role: .destructive) {
                            player.removeFromQueue(at: index)
                        } label: {
                            Label("nowplaying.queue.remove", systemImage: "minus.circle")
                        }
                    }
            }
            .onMove { player.moveInQueue(fromOffsets: $0, toOffset: $1) }
            .onDelete { offsets in
                // High to low so earlier removals don't shift the rest.
                for index in offsets.sorted(by: >) { player.removeFromQueue(at: index) }
            }
        }
        .listStyle(.inset)
        .scrollContentBackground(.hidden)
    }
}

private struct QueueRow: View {
    let track: Track
    let isCurrent: Bool

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                ArtworkView(url: track.thumbnailURL, size: 40)
                if isCurrent {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(.black.opacity(0.45))
                        .frame(width: 40, height: 40)
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(track.title)
                    .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                    .foregroundStyle(isCurrent ? Color.red : Color.primary)
                    .lineLimit(1)
                let subtitle = PlayerState.withoutTypeLabel(track.subtitle)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            if let duration = track.duration {
                Text(duration)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Lyrics

private struct LyricsView: View {
    let player: PlayerState
    let videoId: String?
    let title: String
    let artist: String
    let album: String
    let duration: Double?
    @Environment(AppSettings.self) private var settings
    @State private var model = LyricsViewModel()

    var body: some View {
        Group {
            switch model.state {
            case .idle, .loading:
                ProgressView()
                    .controlSize(.large)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .loaded(let lyrics):
                if lyrics.isSynced {
                    SyncedLyricsScroller(player: player, lines: lyrics.lines,
                                         source: lyrics.source, style: .panel)
                } else {
                    PlainLyricsView(lyrics: lyrics)
                }

            case .unavailable:
                ContentUnavailableView(
                    "nowplaying.lyrics.empty.title",
                    systemImage: "quote.bubble",
                    description: Text(videoId == nil
                        ? String(localized: "nowplaying.lyrics.empty.play")
                        : String(format: String(localized: "nowplaying.lyrics.empty.provider"), settings.lyricsProvider.label))
                )

            case .failed(let message):
                ContentUnavailableView {
                    Label("nowplaying.lyrics.error.title", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("common.retry") {
                        Task { await model.load(query: query, provider: settings.lyricsProvider) }
                    }
                }
            }
        }
        .task(id: taskKey) { await model.load(query: query, provider: settings.lyricsProvider) }
    }

    private var query: LyricsQuery? {
        guard let videoId else { return nil }
        return LyricsQuery(videoId: videoId, title: title, artist: artist,
                           album: album, duration: duration)
    }

    private var taskKey: String { "\(videoId ?? "")|\(settings.lyricsProvider.rawValue)" }
}

// MARK: - Related

private struct RelatedView: View {
    let videoId: String?
    let title: String
    let artist: String
    let album: String
    let duration: Double?
    let player: PlayerState
    let navigate: (EntityDestination) -> Void
    @State private var model = RelatedViewModel()
    @State private var insight = SongInsightViewModel()

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                if insight.isSupported {
                    SongInsightCard(model: insight)
                }
                shelves
            }
            .padding(.vertical, 12)
        }
        .task(id: videoId) { await model.load(videoId: videoId) }
        .task(id: videoId) { await insight.load(query: insightQuery) }
    }

    @ViewBuilder
    private var shelves: some View {
        switch model.state {
        case .idle, .loading:
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)

        case .loaded(let shelves):
            ForEach(shelves) { shelf in
                RelatedShelfView(shelf: shelf, onSelect: select)
            }

        case .unavailable:
            ContentUnavailableView(
                "nowplaying.related.empty.title",
                systemImage: "square.stack",
                description: Text(videoId == nil
                    ? String(localized: "nowplaying.related.empty.play")
                    : String(localized: "nowplaying.related.empty.none"))
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)

        case .failed(let message):
            ContentUnavailableView {
                Label("nowplaying.related.error.title", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("common.retry") {
                    Task { await model.load(videoId: videoId) }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        }
    }

    private var insightQuery: LyricsQuery? {
        guard let videoId else { return nil }
        return LyricsQuery(videoId: videoId, title: title, artist: artist,
                           album: album, duration: duration)
    }

    private func select(_ item: ShelfItem) {
        if let destination = item.entityDestination {
            navigate(destination)
        } else if let videoId = item.videoId {
            player.play(
                title: item.title,
                subtitle: item.subtitle,
                thumbnailURL: item.thumbnailURL,
                videoId: videoId,
                artists: item.artists,
                albumLink: item.albumLink
            )
        }
    }
}

private struct SongInsightCard: View {
    let model: SongInsightViewModel

    var body: some View {
        switch model.state {
        case .idle, .unavailable, .failed:
            EmptyView()

        case .loading:
            shell {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("nowplaying.insight.loading")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

        case .loaded(let insight):
            shell {
                VStack(alignment: .leading, spacing: 10) {
                    Text(insight.summary)
                        .font(.callout)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !insight.mood.isEmpty {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text("nowplaying.insight.mood")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(insight.mood)
                                .font(.caption)
                                .foregroundStyle(.primary)
                        }
                    }

                    if !insight.themes.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(insight.themes, id: \.self) { theme in
                                    Text(theme)
                                        .font(.caption2.weight(.medium))
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(.tint.opacity(0.18), in: Capsule())
                                }
                            }
                        }
                    }

                    Text("nowplaying.insight.disclaimer")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    @ViewBuilder
    private func shell<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("nowplaying.insight.title", systemImage: "sparkles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 16)
    }
}

private struct RelatedShelfView: View {
    let shelf: Shelf
    let onSelect: (ShelfItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(shelf.title)
                .font(.headline)
                .padding(.horizontal, 16)

            if let rows = shelf.gridRows {
                rowGrid(rowsPerColumn: rows)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 16) {
                        ForEach(shelf.items) { item in
                            RelatedCard(item: item) { onSelect(item) }
                        }
                    }
                }
                .contentMargins(.horizontal, 16, for: .scrollContent)
            }
        }
    }

    private func rowGrid(rowsPerColumn: Int) -> some View {
        let columns = stride(from: 0, to: shelf.items.count, by: rowsPerColumn).map {
            Array(shelf.items[$0..<min($0 + rowsPerColumn, shelf.items.count)])
        }
        return ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(alignment: .top, spacing: 8) {
                ForEach(columns, id: \.first?.id) { column in
                    VStack(spacing: 0) {
                        ForEach(column) { item in
                            RelatedRow(item: item) { onSelect(item) }
                        }
                    }
                    .containerRelativeFrame(.horizontal) { width, _ in width - 48 }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 16, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }
}

private struct RelatedRow: View {
    let item: ShelfItem
    let onSelect: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                ArtworkView(url: item.thumbnailURL, circular: item.prefersCircularArtwork, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.callout)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    let subtitle = PlayerState.withoutTypeLabel(item.subtitle)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .background(hovering ? Color.primary.opacity(0.06) : .clear)
            .clipShape(.rect(cornerRadius: 6))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .musicContextMenu(
            title: item.title,
            subtitle: item.subtitle,
            thumbnailURL: item.thumbnailURL,
            videoId: item.videoId,
            playlistId: item.playlistId,
            browseId: item.browseId,
            artists: item.artists,
            albumLink: item.albumLink,
            entityDestination: item.entityDestination,
            likeStatus: item.likeStatus
        )
    }
}

private struct RelatedCard: View {
    let item: ShelfItem
    let onSelect: () -> Void

    private let artworkSize: CGFloat = 132

    var body: some View {
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 6) {
                ArtworkView(url: item.thumbnailURL,
                            circular: item.prefersCircularArtwork,
                            size: artworkSize)

                Text(item.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                let subtitle = PlayerState.withoutTypeLabel(item.subtitle)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .frame(width: artworkSize, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .musicContextMenu(
            title: item.title,
            subtitle: item.subtitle,
            thumbnailURL: item.thumbnailURL,
            videoId: item.videoId,
            playlistId: item.playlistId,
            browseId: item.browseId,
            artists: item.artists,
            albumLink: item.albumLink,
            entityDestination: item.entityDestination,
            likeStatus: item.likeStatus
        )
    }
}

// MARK: - Comments

private struct CommentsView: View {
    let videoId: String?
    let model: CommentsViewModel

    /// Local state, not a NavigationStack: a second one registers a duplicate toolbar back item and crashes AppKit.
    @State private var thread: Comment?

    var body: some View {
        if let thread {
            CommentThreadView(comment: thread, model: model,
                              onBack: { self.thread = nil })
        } else {
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle, .loading:
            ProgressView()
                .controlSize(.large)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .loaded:
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(model.comments) { comment in
                        CommentRow(comment: comment) { thread = comment }
                        Divider()
                    }
                    if model.canLoadMore {
                        LoadMoreFooter { await model.loadMore() }
                    }
                }
                .padding(.vertical, 4)
            }

        case .unavailable:
            ContentUnavailableView(
                "nowplaying.comments.empty.title",
                systemImage: "text.bubble",
                description: Text(videoId == nil
                    ? String(localized: "nowplaying.comments.empty.play")
                    : String(localized: "nowplaying.comments.empty.none"))
            )

        case .failed(let message):
            ContentUnavailableView {
                Label("nowplaying.comments.error.title", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("common.retry") {
                    Task { await model.load(videoId: videoId) }
                }
            }
        }
    }
}

private struct CommentRow: View {
    let comment: Comment
    let onOpenThread: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            CommentContentView(comment: comment)

            if comment.replyToken != nil {
                Button(action: onOpenThread) {
                    HStack(spacing: 4) {
                        Text(repliesLabel)
                        Image(systemName: "chevron.right")
                    }
                    .font(.caption.weight(.medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .padding(.leading, 42)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var repliesLabel: String {
        if let count = comment.replyCount {
            return String(format: String(localized: "nowplaying.comments.replies.count"), count)
        }
        return String(localized: "nowplaying.comments.replies.view")
    }
}

private struct CommentThreadView: View {
    let comment: Comment
    let model: CommentsViewModel
    let onBack: () -> Void

    @State private var replies: [Comment] = []
    @State private var nextToken: String?
    @State private var isLoading = true
    @State private var isLoadingMore = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Button(action: onBack) {
                    Label("nowplaying.tab.comments", systemImage: "chevron.left")
                        .font(.callout.weight(.medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    CommentContentView(comment: comment)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                Divider()

                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }

                ForEach(replies) { reply in
                    CommentContentView(comment: reply)
                        .padding(.leading, 20)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    Divider()
                }

                if nextToken != nil {
                    LoadMoreFooter { await loadMore() }
                }
                }
                .padding(.vertical, 4)
            }
        }
        .task {
            guard isLoading else { return }
            let page = await model.replyPage(for: comment, after: nil)
            replies = page.replies
            nextToken = page.next
            isLoading = false
        }
    }

    private func loadMore() async {
        guard let token = nextToken, !isLoadingMore else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        let page = await model.replyPage(for: comment, after: token)
        replies.append(contentsOf: page.replies)
        nextToken = page.next
    }
}

private struct LoadMoreFooter: View {
    let load: () async -> Void

    var body: some View {
        ProgressView()
            .controlSize(.small)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .onAppear { Task { await load() } }
    }
}

private struct CommentContentView: View {
    let comment: Comment

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ArtworkView(url: comment.authorThumbnailURL, circular: true, size: 32)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(comment.author)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if comment.isVerified {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 9))
                            .foregroundStyle(.secondary)
                    }
                    if let time = comment.publishedTime {
                        Text(time)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }

                Text(comment.text)
                    .font(.callout)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)

                HStack(spacing: 14) {
                    if let likes = comment.likeCount {
                        Label(likes, systemImage: "hand.thumbsup")
                    }
                    if let replies = comment.replyCount {
                        Label(replies, systemImage: "bubble.left")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
    }
}

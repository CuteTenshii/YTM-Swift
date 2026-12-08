//
//  ContentView.swift
//  YT Music
//
//  App shell: a YT Music–style sidebar, a persistent now-playing bar, and a
//  queue/lyrics inspector that slides in from the right.
//

import SwiftUI
import AppKit

struct ContentView: View {
    enum Section: String, CaseIterable, Identifiable {
        case home = "Home"
        case explore = "Explore"
        case library = "Library"
        case uploads = "Uploads"
        case history = "History"

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .home:     "nav.home"
            case .explore:  "nav.explore"
            case .library:  "nav.library"
            case .uploads:  "nav.uploads"
            case .history:  "nav.history"
            }
        }

        var icon: String {
            switch self {
            case .home:     "house.fill"
            case .explore:  "square.grid.2x2.fill"
            case .library:  "books.vertical.fill"
            case .uploads:  "square.and.arrow.up.fill"
            case .history:  "clock.arrow.circlepath"
            }
        }
    }

    @Environment(PlayerState.self) private var player
    @Environment(AuthStore.self) private var auth
    @Environment(Navigator.self) private var navigator
    @Environment(PlaylistCoordinator.self) private var playlists
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var nowPlayingBarHeight: CGFloat = 0

    @State private var comments = CommentsViewModel()
    @State private var library = LibraryViewModel()
    /// Held here, not in the toolbar item, which AppKit recreates on relayout.
    @State private var avatar: NSImage?

    private var toastBottomInset: CGFloat {
        let bar = navigator.showingImmersiveLyrics || player.nowPlaying == nil ? 0 : nowPlayingBarHeight
        return bar + 16
    }

    var body: some View {
        @Bindable var auth = auth
        @Bindable var navigator = navigator

        ZStack {
            VStack(spacing: 0) {
                if auth.sessionExpired {
                    SessionExpiredBanner(auth: auth)
                }

                NavigationSplitView {
                    List(selection: $navigator.section) {
                        ForEach(Section.allCases) { section in
                            Label(section.title, systemImage: section.icon)
                                .tag(section)
                        }
                        SidebarLibraryItems(model: library)
                    }
                    .navigationSplitViewColumnWidth(min: 180, ideal: 200)
                    .toolbar {
                        ToolbarItem { AccountControl(auth: auth, avatar: avatar) }
                    }
                } detail: {
                    switch navigator.section {
                    case .home:
                        HomeView()
                    case .explore:
                        ExploreView()
                    case .library:
                        LibraryView(model: library)
                    case .uploads:
                        UploadsView()
                    case .history:
                        HistoryView()
                    }
                }
                .inspector(isPresented: $navigator.showingPanel) {
                    NowPlayingPanelView(player: player, tab: $navigator.panelTab,
                                        navigate: navigator.open, comments: comments)
                }

                // Docked full-width row, never an overlay.
                if player.nowPlaying != nil {
                    NowPlayingBar(
                        player: player,
                        isSignedIn: auth.isSignedIn,
                        navigate: navigator.open,
                        showingPanel: $navigator.showingPanel,
                        panelTab: $navigator.panelTab,
                        showingImmersiveLyrics: $navigator.showingImmersiveLyrics
                    )
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { nowPlayingBarHeight = $0 }
                }
            }
            // Hidden while immersive is up so nothing floats over the overlay.
            .toolbar(navigator.showingImmersiveLyrics ? .hidden : .automatic, for: .windowToolbar)
            .toolbar(removing: .title)

            // Sibling layer, not an overlay, so .ignoresSafeArea() bleeds edge-to-edge; the GeometryReader reads the top inset for the notch.
            if navigator.showingImmersiveLyrics {
                GeometryReader { geo in
                    ImmersiveLyricsView(player: player,
                                        isPresented: $navigator.showingImmersiveLyrics,
                                        safeAreaTop: geo.safeAreaInsets.top)
                        .ignoresSafeArea()
                }
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .overlay(alignment: .bottom) {
            ToastOverlay(center: toasts)
                .padding(.horizontal, 24)
                .padding(.bottom, toastBottomInset)
        }
        .sheet(isPresented: $auth.isPresentingLogin) {
            LoginView()
                .environment(auth)
        }
        .sheet(isPresented: playlistSheetBinding) {
            if let add = playlists.pending {
                AddToPlaylistSheet(add: add) { playlists.dismiss() }
            }
        }
        .sheet(item: $navigator.creditsRequest) { request in
            SongCreditsSheet(request: request) { navigator.creditsRequest = nil }
        }
        .task(id: auth.generation) { await library.load(isSignedIn: auth.isSignedIn) }
        .task(id: auth.account?.avatarURL) { avatar = await AvatarBadge.load(auth.account?.avatarURL) }
    }

    private var playlistSheetBinding: Binding<Bool> {
        Binding(get: { playlists.pending != nil }, set: { if !$0 { playlists.dismiss() } })
    }
}

private struct SessionExpiredBanner: View {
    let auth: AuthStore

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.black)
            Text("session.expired.message")
                .foregroundStyle(.black)
                .font(.callout.weight(.medium))
            Spacer(minLength: 8)
            Button("common.sign_in") { auth.isPresentingLogin = true }
                .buttonStyle(.borderedProminent)
                .tint(.black)
            Button {
                auth.dismissExpiredNotice()
            } label: {
                Image(systemName: "xmark").foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .help("common.close")
            .accessibilityLabel("common.close")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(.yellow)
    }
}

private struct SidebarLibraryItems: View {
    let model: LibraryViewModel

    @Environment(PlayerState.self) private var player
    @Environment(Navigator.self) private var navigator

    var body: some View {
        if case .loaded(let page) = model.state {
            let items = page.shelves.flatMap(\.items)
            SwiftUI.Section("nav.library") {
                ForEach(items) { item in
                    Button { open(item) } label: {
                        HStack(spacing: 8) {
                            ArtworkView(url: item.thumbnailURL,
                                        circular: item.prefersCircularArtwork, size: 32)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title).lineLimit(1)
                                if !item.subtitle.isEmpty {
                                    Text(item.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .help(item.title)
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
                    .onAppear {
                        if item.id == items.last?.id { Task { await model.loadMoreLanding() } }
                    }
                }
            }
        }
    }

    private func open(_ item: ShelfItem) {
        if let destination = item.entityDestination {
            navigator.section = .library
            navigator.open(destination)
        } else if let videoId = item.videoId {
            player.play(title: item.title, subtitle: item.subtitle, thumbnailURL: item.thumbnailURL,
                        videoId: videoId, artists: item.artists, albumLink: item.albumLink)
        }
    }
}

private struct AccountControl: View {
    @Environment(Navigator.self) private var navigator
    let auth: AuthStore
    /// Pre-rendered circular badge: menu labels ignore SwiftUI frame/clip modifiers.
    let avatar: NSImage?

    var body: some View {
        switch auth.state {
        case .unknown:
            ProgressView().controlSize(.small)
        case .signedOut:
            Button {
                auth.isPresentingLogin = true
            } label: {
                Label("common.sign_in", systemImage: "person.crop.circle")
            }
            .help("common.sign_in")
        case .signedIn:
            Menu {
                Button(profileTitle) { Task { await openProfile() } }
                    .disabled(profileHandle == nil)
                SettingsLink { Text("account.menu.settings") }
                Divider()
                Button("account.menu.sign_out", role: .destructive) {
                    Task { await auth.signOut() }
                }
            } label: {
                avatarView
            }
            .menuIndicator(.hidden)
            .help(auth.account?.name ?? String(localized: "account.menu.help"))
            .accessibilityLabel(auth.account?.name ?? String(localized: "account.menu.help"))
        }
    }

    private var profileTitle: String {
        let name = auth.account?.name ?? String(localized: "account.menu.signed_in")
        guard let handle = auth.account?.handle, !handle.isEmpty else { return name }
        return "\(name) (\(handle))"
    }

    private var profileHandle: String? {
        auth.account?.handle.hasPrefix("@") == true ? auth.account?.handle : nil
    }

    private func openProfile() async {
        guard let handle = profileHandle,
              let link = try? await InnerTubeClient.shared.resolveHandle(handle) else { return }
        navigator.open(link.destination)
    }

    @ViewBuilder
    private var avatarView: some View {
        if let avatar {
            Image(nsImage: avatar)
        } else {
            // No resizable/frame here: those don't stick inside menu labels.
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 18))
                .foregroundStyle(.secondary)
        }
    }
}

private enum AvatarBadge {
    static func load(_ url: URL?) async -> NSImage? {
        guard let url,
              let image = try? await ImageCache.shared.image(for: url, minPixelSize: 44) else { return nil }
        return circular(image, side: 22)
    }

    /// Mask baked into the bitmap (2x pixels) so it renders inside a menu label; elsewhere use `ArtworkView`.
    static func circular(_ image: NSImage, side: CGFloat) -> NSImage {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(side * 2), pixelsHigh: Int(side * 2),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = NSSize(width: side, height: side)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let rect = NSRect(x: 0, y: 0, width: side, height: side)
        NSBezierPath(ovalIn: rect).addClip()
        let src = image.size
        if src.width > 0, src.height > 0 {
            let scale = max(rect.width / src.width, rect.height / src.height)
            let w = src.width * scale, h = src.height * scale
            image.draw(in: NSRect(x: (rect.width - w) / 2, y: (rect.height - h) / 2, width: w, height: h))
        }
        NSGraphicsContext.current = nil
        NSGraphicsContext.restoreGraphicsState()
        let badge = NSImage(size: rep.size)
        badge.addRepresentation(rep)
        return badge
    }
}

private struct NowPlayingBar: View {
    @Environment(PluginHost.self) private var pluginHost
    let player: PlayerState
    let isSignedIn: Bool
    let navigate: (EntityDestination) -> Void
    @Binding var showingPanel: Bool
    @Binding var panelTab: NowPlayingPanelTab
    @Binding var showingImmersiveLyrics: Bool

    var body: some View {
        VStack(spacing: 0) {
            Divider().overlay(.primary.opacity(0.1))
            HStack(spacing: 16) {
                // Side clusters grow equally so the transport block stays centered.
                HStack(spacing: 14) {
                    trackInfo
                    if isSignedIn || votes != nil || player.likeCount != nil {
                        ratingControls
                    }
                    Spacer(minLength: 0)
                }
                .frame(minWidth: sideWidth, maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 6) {
                    transportControls
                    scrubber
                }
                .frame(maxWidth: 420)
                .layoutPriority(1)

                HStack(spacing: 16) {
                    Spacer(minLength: 0)
                    volumeControl
                        .frame(width: 130)
                    if player.isEpisode {
                        speedMenu
                    }
                    panelButton(.queue)
                    panelButton(player.isEpisode ? .details : .lyrics)
                    immersiveLyricsButton
                }
                .frame(minWidth: sideWidth, maxWidth: .infinity, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
    }

    private var immersiveLyricsButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.3)) { showingImmersiveLyrics = true }
        } label: {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help("player.fullscreen_lyrics")
        .accessibilityLabel("player.fullscreen_lyrics")
    }

    private func panelButton(_ tab: NowPlayingPanelTab) -> some View {
        let active = showingPanel && panelTab == tab
        return Button {
            if active {
                showingPanel = false
            } else {
                panelTab = tab
                showingPanel = true
            }
        } label: {
            Image(systemName: tab.icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(active ? Color.red : Color.secondary)
        }
        .buttonStyle(.plain)
        .help(tab.title)
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private let sideWidth: CGFloat = 300

    // MARK: - Track info (with clickable artists / album)

    @ViewBuilder
    private var trackInfo: some View {
        if let nowPlaying = player.nowPlaying {
            HStack(spacing: 12) {
                ArtworkView(url: nowPlaying.thumbnailURL, size: 52)

                VStack(alignment: .leading, spacing: 2) {
                    Text(nowPlaying.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    subtitle(nowPlaying)
                }
            }
            .contentShape(.rect)
            .musicContextMenu(
                title: nowPlaying.title,
                subtitle: nowPlaying.subtitle,
                thumbnailURL: nowPlaying.thumbnailURL,
                videoId: nowPlaying.videoId,
                playlistId: nil,
                browseId: nil,
                artists: nowPlaying.artists,
                albumLink: nowPlaying.albumLink,
                likeStatus: player.likeStatus
            )
        }
    }

    @ViewBuilder
    private func subtitle(_ nowPlaying: PlayerState.NowPlaying) -> some View {
        if !nowPlaying.artists.isEmpty {
            // Plain-text artist with a linked album would render a stray bullet album; fall back to the full subtitle.
            linksRow(artists: nowPlaying.artists, album: nowPlaying.albumLink)
        } else {
            let text = PlayerState.withoutTypeLabel(nowPlaying.subtitle)
            Text(text.isEmpty ? "-" : text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    /// Layout priority falls left to right so an over-long line truncates from the right as a whole.
    private func linksRow(artists: [EntityLink], album: EntityLink?) -> some View {
        let total = artists.count + (album == nil ? 0 : 1)
        return HStack(spacing: 0) {
            ForEach(Array(artists.enumerated()), id: \.offset) { index, link in
                if index > 0 {
                    Text(", ")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .layoutPriority(Double(total - index))
                }
                EntityLinkButton(link: link) { navigate(link.destination) }
                    .layoutPriority(Double(total - index))
            }
            if let album {
                Text(" • ")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                EntityLinkButton(link: album) { navigate(album.destination) }
                    .layoutPriority(0)
            }
        }
        .lineLimit(1)
    }

    // MARK: - Like

    private var votes: VoteCounts? {
        pluginHost.enabled(ReturnYouTubeDislikePlugin.self)?.votes
    }

    private var likeCount: Int? {
        guard let count = player.likeCount else { return votes?.likes }
        return player.likeStatus == .liked ? count + 1 : count
    }

    private var ratingControls: some View {
        HStack(spacing: 10) {
            ratingButton(
                icon: "hand.thumbsup", filledIcon: "hand.thumbsup.fill",
                isOn: player.likeStatus == .liked, count: likeCount,
                help: player.likeStatus == .liked ? String(localized: "player.like.remove") : String(localized: "player.like"),
                action: player.toggleLike)
            ratingButton(
                icon: "hand.thumbsdown", filledIcon: "hand.thumbsdown.fill",
                isOn: player.likeStatus == .disliked, count: votes?.dislikes,
                help: player.likeStatus == .disliked ? String(localized: "player.dislike.remove") : String(localized: "player.dislike"),
                action: player.toggleDislike)
        }
    }

    private func ratingButton(icon: String, filledIcon: String, isOn: Bool, count: Int?,
                              help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: isOn ? filledIcon : icon)
                    .font(.system(size: 15, weight: .semibold))
                if let count {
                    Text(count, format: .number.notation(.compactName))
                        .font(.caption.monospacedDigit())
                }
            }
            .foregroundStyle(isOn ? Color.red : Color.secondary)
        }
        .buttonStyle(.plain)
        .disabled(!isSignedIn || player.isUpdatingLike)
        .help(help)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(help)
        .accessibilityValue(count.map { $0.formatted(.number.notation(.compactName)) } ?? "")
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }

    // MARK: - Transport

    private var transportControls: some View {
        HStack(spacing: 18) {
            Button(action: player.toggleShuffle) {
                Image(systemName: "shuffle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(shuffleTint)
            }
            .buttonStyle(.plain)
            .disabled(player.queue.isEmpty)
            .help("common.shuffle")
            .accessibilityLabel("common.shuffle")
            .accessibilityAddTraits(player.isShuffled ? .isSelected : [])

            Button(action: player.previous) {
                Image(systemName: "backward.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(player.canGoPrevious ? Color.primary : Color.secondary)
            }
            .buttonStyle(.plain)
            .disabled(!player.canGoPrevious)
            .help("menu.controls.previous")
            .accessibilityLabel("menu.controls.previous")

            if player.isEpisode {
                skipButton(seconds: -PlayerState.skipBackSeconds, icon: "gobackward.15")
            }

            playButton

            if player.isEpisode {
                skipButton(seconds: PlayerState.skipForwardSeconds, icon: "goforward.30")
            }

            Button(action: player.next) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(player.canGoNext ? Color.primary : Color.secondary)
            }
            .buttonStyle(.plain)
            .disabled(!player.canGoNext)
            .help("menu.controls.next")
            .accessibilityLabel("menu.controls.next")

            Button(action: player.cycleRepeatMode) {
                Image(systemName: repeatIcon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(player.repeatMode == .off ? Color.secondary : Color.red)
            }
            .buttonStyle(.plain)
            .help("player.repeat")
            .accessibilityLabel("player.repeat")
            .accessibilityValue(repeatModeName)
        }
    }

    private func skipButton(seconds: Double, icon: String) -> some View {
        Button { player.skip(by: seconds) } label: {
            Image(systemName: icon)
                .font(.system(size: 18))
        }
        .buttonStyle(.plain)
        .help(skipLabel(seconds))
        .accessibilityLabel(skipLabel(seconds))
    }

    private func skipLabel(_ seconds: Double) -> String {
        String(format: String(localized: seconds < 0 ? "player.skip.back" : "player.skip.forward"), Int(abs(seconds)))
    }

    private var speedMenu: some View {
        @Bindable var player = player
        return Menu {
            Picker("player.speed", selection: $player.playbackRate) {
                ForEach(PlayerState.playbackRates, id: \.self) { rate in
                    Text(PlayerState.speedLabel(rate)).tag(rate)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Text(PlayerState.speedLabel(player.playbackRate))
                .font(.caption.weight(.semibold).monospacedDigit())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("player.speed.help")
    }

    private var repeatModeName: String {
        switch player.repeatMode {
        case .off: String(localized: "player.repeat.off")
        case .all: String(localized: "player.repeat.all")
        case .one: String(localized: "player.repeat.one")
        }
    }

    private var repeatIcon: String {
        switch player.repeatMode {
        case .off, .all: "repeat"
        case .one:       "repeat.1"
        }
    }

    private var shuffleTint: Color {
        if player.queue.isEmpty { return .secondary }
        return player.isShuffled ? .red : .secondary
    }

    @ViewBuilder
    private var playButton: some View {
        if player.isLoading || player.isBuffering {
            LoadingPlayButton(size: 36)
        } else if player.loadError != nil {
            Button(action: player.retry) {
                Image(systemName: "arrow.clockwise.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .help("player.retry.help")
            .accessibilityLabel("common.retry")
        } else {
            Button(action: player.togglePlayPause) {
                Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(.primary)
            }
            .buttonStyle(.plain)
            .help(player.isPlaying ? String(localized: "menu.controls.pause") : String(localized: "common.play"))
            .accessibilityLabel(player.isPlaying ? String(localized: "menu.controls.pause") : String(localized: "common.play"))
        }
    }

    // MARK: - Volume

    private var volumeControl: some View {
        HStack(spacing: 8) {
            Button { player.isMuted.toggle() } label: {
                Image(systemName: volumeIcon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 22)
            }
            .buttonStyle(.plain)
            .help(player.isMuted ? String(localized: "player.unmute") : String(localized: "player.mute"))
            .accessibilityLabel(player.isMuted ? String(localized: "player.unmute") : String(localized: "player.mute"))
            Slider(value: Binding(get: { player.isMuted ? 0 : player.volume }, set: { player.volume = $0 }), in: 0...1)
                .controlSize(.small)
                .tint(.primary)
        }
    }

    private var volumeIcon: String {
        switch player.isMuted ? 0 : player.volume {
        case ..<0.01: "speaker.slash.fill"
        case ..<0.5:  "speaker.wave.1.fill"
        default:      "speaker.wave.2.fill"
        }
    }

    // MARK: - Scrubber

    private var scrubber: some View {
        HStack(spacing: 8) {
            Text(timeString(player.currentTime))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)

            SeekBar(
                currentTime: player.currentTime,
                bufferedTime: player.bufferedTime,
                duration: player.duration,
                onSeek: { player.seek(to: $0) }
            )

            Text(timeString(player.duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func timeString(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct EntityLinkButton: View {
    let link: EntityLink
    var font: Font = .caption
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text(link.name)
                .font(font)
                .foregroundStyle(hovering ? Color.primary : Color.secondary)
                .underline(hovering)
                .lineLimit(1)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(link.name)
    }
}

struct SeekBar: View {
    let currentTime: Double
    let bufferedTime: Double
    let duration: Double
    let onSeek: (Double) -> Void

    @State private var dragTime: Double?

    private let trackHeight: CGFloat = 4
    private let thumbSize: CGFloat = 11

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let played = dragTime ?? currentTime

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.primary.opacity(0.15))
                    .frame(height: trackHeight)

                Capsule()
                    .fill(.primary.opacity(0.3))
                    .frame(width: width * fraction(bufferedTime), height: trackHeight)

                Capsule()
                    .fill(.red)
                    .frame(width: width * fraction(played), height: trackHeight)

                Circle()
                    .fill(.primary)
                    .frame(width: thumbSize, height: thumbSize)
                    .offset(x: width * fraction(played) - thumbSize / 2)
            }
            .frame(height: thumbSize)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        dragTime = time(at: value.location.x, width: width)
                    }
                    .onEnded { value in
                        onSeek(time(at: value.location.x, width: width))
                        dragTime = nil
                    }
            )
        }
        .frame(height: thumbSize)
    }

    private func fraction(_ time: Double) -> Double {
        guard duration > 0 else { return 0 }
        return min(max(time / duration, 0), 1)
    }

    private func time(at x: CGFloat, width: CGFloat) -> Double {
        guard width > 0 else { return 0 }
        return min(max(Double(x / width), 0), 1) * duration
    }
}

#Preview {
    ContentView()
        .environment(PlayerState())
        .environment(AuthStore())
        .environment(Navigator())
        .environment(PlaylistCoordinator())
        .environment(AppSettings())
        .environment(ToastCenter())
        .frame(width: 1000, height: 700)
}

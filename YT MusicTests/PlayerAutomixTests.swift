//
//  PlayerAutomixTests.swift
//  YT MusicTests
//

import Testing
import Foundation
@testable import YT_Music

@Suite("PlayerState automix")
@MainActor
struct PlayerStateAutomixTests {

    private func tracks(_ ids: [String]) -> [Track] {
        ids.enumerated().map { i, id in
            Track(index: i + 1, title: "T\(i)", subtitle: "A", duration: nil,
                  thumbnailURL: nil, videoId: id)
        }
    }

    @Test("Autoplay: an album queue continues into the album's automix, attributed to it")
    func autoplayAlbumAutomix() async {
        let resolver = StubResolver()
        let radio = StubRadio(
            tracks: tracks(["song1", "song2"]),
            automixes: ["OLAK1": ("RDAMPLOLAK1", RadioPage(tracks: tracks(["b", "m1", "m2"]), continuation: nil))]
        )
        let p = PlayerState(audio: FakeAudioOutput(), resolver: resolver, radioProvider: radio)
        p.play(tracks(["a", "b"]), startAt: 1, playlistId: "OLAK1")

        await p.appendRadio(seed: "b")
        #expect(p.queue.map(\.videoId) == ["a", "b", "m1", "m2"])

        p.next()
        await eventually { resolver.calls.calls.count == 2 }
        #expect(resolver.calls.calls.last?.playlistId == "RDAMPLOLAK1")
    }

    @Test("Autoplay: a playlist without an automix falls back to the song's radio")
    func autoplayPlaylistWithoutAutomix() async {
        let resolver = StubResolver()
        let p = PlayerState(audio: FakeAudioOutput(), resolver: resolver,
                            radioProvider: StubRadio(tracks: tracks(["r1", "r2"])))
        p.play(tracks(["a", "b"]), startAt: 1, playlistId: "PL1")

        await p.appendRadio(seed: "b")
        #expect(p.queue.map(\.videoId) == ["a", "b", "r1", "r2"])

        p.next()
        await eventually { resolver.calls.calls.count == 2 }
        #expect(resolver.calls.calls.last?.playlistId == MixIds.songRadio(for: "b"))
    }
}

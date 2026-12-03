//
//  PlayerQueueSourceTests.swift
//  YT MusicTests
//

import Testing
import Foundation
@testable import YT_Music

@Suite("PlayerState queue source")
@MainActor
struct PlayerStateQueueSourceTests {

    private func tracks(_ ids: [String]) -> [Track] {
        ids.enumerated().map { i, id in
            Track(index: i + 1, title: "T\(i)", subtitle: "A", duration: nil,
                  thumbnailURL: nil, videoId: id)
        }
    }

    @Test("Play all takes the server's queue name")
    func playAllTakesServerSource() async {
        let p = PlayerState(audio: FakeAudioOutput(), resolver: StubResolver(),
                            radioProvider: StubRadio(watchQueueTracks: tracks(["a", "b"]), source: "Chill Mix"))
        await p.loadAndPlayAll(videoId: nil, playlistId: "RDTMAK1")
        #expect(p.queueSource == "Chill Mix")
    }

    @Test("A one-off gains its radio's name once autoplay fills the queue")
    func oneOffTakesRadioSource() async {
        let p = PlayerState(audio: FakeAudioOutput(), resolver: StubResolver(),
                            radioProvider: StubRadio(tracks: tracks(["seed", "r1"]), source: "Seed Mix"))
        p.play(title: "Seed", subtitle: "A", thumbnailURL: nil, videoId: "seed")
        #expect(p.queueSource == nil)

        await p.appendRadio(seed: "seed")
        #expect(p.queueSource == "Seed Mix")
    }

    @Test("An album keeps its name after continuing into its automix")
    func albumKeepsSourceThroughAutomix() async {
        let radio = StubRadio(automixes: [
            "OLAK1": ("RDAMPLOLAK1", RadioPage(tracks: tracks(["m1"]), continuation: nil, source: "Stations")),
        ])
        let p = PlayerState(audio: FakeAudioOutput(), resolver: StubResolver(), radioProvider: radio)
        p.play(tracks(["a", "b"]), startAt: 1, playlistId: "OLAK1", source: "Discovery")

        await p.appendRadio(seed: "b")
        #expect(p.queue.map(\.videoId) == ["a", "b", "m1"])
        #expect(p.queueSource == "Discovery")
    }

    @Test("The queue name survives a relaunch")
    func sourcePersists() {
        let store = InMemoryStore()
        let p = PlayerState(audio: FakeAudioOutput(), resolver: StubResolver(), store: store)
        p.play(tracks(["a", "b"]), startAt: 0, source: "Discovery")

        let restored = PlayerState(audio: FakeAudioOutput(), resolver: StubResolver(), store: store)
        #expect(restored.queueSource == "Discovery")
    }
}

//
//  WatchNextParserTests.swift
//  YT MusicTests
//

import Testing
import Foundation
@testable import YT_Music

@Suite("Watch-next (radio) parser")
struct WatchNextParserTests {

    private let fixture = """
    {"contents":{"singleColumnMusicWatchNextResultsRenderer":{"tabbedRenderer":
    {"watchNextTabbedResultsRenderer":{"tabs":[{"tabRenderer":{"content":
    {"musicQueueRenderer":{"header":{"musicQueueHeaderRenderer":{"title":{"runs":[{"text":"Playing from"}]},
    "subtitle":{"runs":[{"text":"Discovery"}]}}},"content":{"playlistPanelRenderer":{"contents":[
    {"playlistPanelVideoRenderer":{"videoId":"seed","title":{"runs":[{"text":"Seed Song"}]},
    "longBylineText":{"runs":[{"text":"Artist A"}]},"lengthText":{"runs":[{"text":"3:01"}]},
    "thumbnail":{"thumbnails":[{"url":"https://x/1.jpg","width":60,"height":60},
    {"url":"https://x/2.jpg","width":120,"height":120}]}}},
    {"playlistPanelVideoRenderer":{"videoId":"n2","title":{"runs":[{"text":"Next Song"}]},
    "longBylineText":{"runs":[{"text":"Artist B"}]},"lengthText":{"runs":[{"text":"2:45"}]}}},
    {"playlistPanelVideoWrapperRenderer":{"primaryRenderer":{"playlistPanelVideoRenderer":{"videoId":"song3",
    "title":{"runs":[{"text":"Wrapped Song"}]}}},"counterpart":[{"counterpartRenderer":{"playlistPanelVideoRenderer":
    {"videoId":"video3","title":{"runs":[{"text":"Wrapped Song"}]}}}}]}},
    {"automixPreviewVideoRenderer":{"content":{"automixPlaylistVideoRenderer":{"navigationEndpoint":
    {"watchPlaylistEndpoint":{"playlistId":"RDAMPLOLAK1","params":"wAEB8gECeAE%3D"}}}}}}
    ],"continuations":[{"nextRadioContinuationData":{"continuation":"tok1"}}]}}}}}}]}}}}}
    """

    @Test("Extracts playable tracks, best thumbnail, and skips non-video rows")
    func parsesQueue() throws {
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data(fixture.utf8))
        let tracks = WatchNextParser.parse(response)

        #expect(tracks.count == 3)   // the automix row has no videoId → skipped
        #expect(tracks[0].videoId == "seed")
        #expect(tracks[0].title == "Seed Song")
        #expect(tracks[0].subtitle == "Artist A")
        #expect(tracks[0].duration == "3:01")
        #expect(tracks[0].thumbnailURL?.absoluteString == "https://x/2.jpg")  // highest width
        #expect(tracks[1].videoId == "n2")
        #expect(tracks[1].subtitle == "Artist B")
        #expect(tracks[2].videoId == "song3")   // a signed-in wrapper yields its song, not the music video
    }

    @Test("Reads the queue header's Playing from name")
    func parsesQueueSource() throws {
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data(fixture.utf8))
        #expect(WatchNextParser.queueSource(response) == "Discovery")
    }

    @Test("Extracts the automix the queue continues into")
    func parsesAutomixEndpoint() throws {
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data(fixture.utf8))
        let endpoint = WatchNextParser.automixEndpoint(response)
        #expect(endpoint?.playlistId == "RDAMPLOLAK1")
        #expect(endpoint?.params == "wAEB8gECeAE%3D")
    }

    @Test("Extracts the panel's continuation token, when present")
    func parsesContinuationToken() throws {
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data(fixture.utf8))
        #expect(WatchNextParser.continuationToken(response) == "tok1")
    }

    @Test("No continuation token when the panel doesn't carry one")
    func noContinuationTokenWhenAbsent() throws {
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data("{}".utf8))
        #expect(WatchNextParser.continuationToken(response) == nil)
    }

    // A follow-up `next` response fetched by resending a continuation token:
    // same panel shape, nested under `continuationContents` instead.
    private let continuationFixture = """
    {"continuationContents":{"playlistPanelContinuation":{"contents":[
    {"playlistPanelVideoRenderer":{"videoId":"n3","title":{"runs":[{"text":"Third Song"}]},
    "longBylineText":{"runs":[{"text":"Artist C"}]}}}
    ],"continuations":[{"nextRadioContinuationData":{"continuation":"tok2"}}]}}}
    """

    @Test("Parses a continuation batch's tracks and next token")
    func parsesContinuationBatch() throws {
        let response = try JSONDecoder().decode(RadioContinuationResponse.self, from: Data(continuationFixture.utf8))
        let tracks = WatchNextParser.parse(response)

        #expect(tracks.count == 1)
        #expect(tracks[0].videoId == "n3")
        #expect(tracks[0].title == "Third Song")
        #expect(WatchNextParser.continuationToken(response) == "tok2")
    }

    @Test("An unrecognized response yields no tracks")
    func emptyOnGarbage() throws {
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data("{}".utf8))
        #expect(WatchNextParser.parse(response).isEmpty)
    }

    private let likeFixture = """
    {"playerOverlays":{"playerOverlayRenderer":{"actions":[
    {"likeButtonRenderer":{"likeStatus":"LIKE","target":{"videoId":"vid"}}}
    ]}}}
    """

    @Test("Reads the seed track's like status from the player overlay")
    func parsesLikeStatus() throws {
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data(likeFixture.utf8))
        #expect(WatchNextParser.likeStatus(response, expecting: "vid") == .liked)
    }

    @Test("Like status defaults to indifferent when absent or for a different video")
    func likeStatusDefaults() throws {
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data(likeFixture.utf8))
        // Mismatched videoId: do not mislabel this track.
        #expect(WatchNextParser.likeStatus(response, expecting: "other") == .indifferent)

        let empty = try JSONDecoder().decode(WatchNextResponse.self, from: Data("{}".utf8))
        #expect(WatchNextParser.likeStatus(empty, expecting: "vid") == .indifferent)
    }

    @Test("Reads the like count from the action bar view model")
    func parsesLikeCount() throws {
        let json = """
        {"playerOverlays":{"playerOverlayRenderer":{"videoActionBar":{"videoActionBarViewModel":
        {"buttons":[{"buttonViewModel":{"segmentedLikeDislikeButtonViewModel":
        {"likeCountEntity":{"likeCountIfLikedNumber":"1001","likeCountIfIndifferentNumber":"1000"}}}}]}}}}}
        """
        let response = try JSONDecoder().decode(WatchNextResponse.self, from: Data(json.utf8))
        #expect(WatchNextParser.likeCount(response) == 1000)

        let empty = try JSONDecoder().decode(WatchNextResponse.self, from: Data("{}".utf8))
        #expect(WatchNextParser.likeCount(empty) == nil)
    }
}

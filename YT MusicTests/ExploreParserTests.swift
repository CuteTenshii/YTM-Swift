//
//  ExploreParserTests.swift
//  YT MusicTests
//

import Testing
import Foundation
@testable import YT_Music

@Suite("Explore parser")
struct ExploreParserTests {

    private let fixture = """
    {"contents":{"singleColumnBrowseResultsRenderer":{"tabs":[{"tabRenderer":{"content":{"sectionListRenderer":{"contents":[
      {"musicCarouselShelfRenderer":{
        "header":{"musicCarouselShelfBasicHeaderRenderer":{
          "title":{"runs":[{"text":"New albums & singles"}]},
          "moreContentButton":{"buttonRenderer":{
            "text":{"runs":[{"text":"More"}]},
            "navigationEndpoint":{"browseEndpoint":{
              "browseId":"FEmusic_new_releases_albums",
              "browseEndpointContextSupportedConfigs":{"browseEndpointContextMusicConfig":{"pageType":"MUSIC_PAGE_TYPE_PLAYLIST"}}
            }}
          }}
        }},
        "contents":[
          {"musicTwoRowItemRenderer":{
            "title":{"runs":[{"text":"Some Album"}]},
            "subtitle":{"runs":[{"text":"Some Artist"}]},
            "navigationEndpoint":{"browseEndpoint":{
              "browseId":"MPREb_xyz",
              "browseEndpointContextSupportedConfigs":{"browseEndpointContextMusicConfig":{"pageType":"MUSIC_PAGE_TYPE_ALBUM"}}
            }}
          }}
        ]
      }},
      {"gridRenderer":{
        "header":{"gridHeaderRenderer":{"title":{"runs":[{"text":"Moods & genres"}]}}},
        "items":[
          {"musicNavigationButtonRenderer":{"buttonText":{"runs":[{"text":"Chill"}]}}}
        ]
      }}
    ]}}}}]}}}
    """

    @Test("Parses new-release carousels and skips card-less chip grids")
    func parsesCarouselsSkipsChips() throws {
        let response = try JSONDecoder().decode(BrowseResponse.self, from: Data(fixture.utf8))
        let shelves = ExploreParser.parse(response)

        // The mood/genre grid has no card renderers, so only the carousel survives.
        #expect(shelves.count == 1)
        let shelf = try #require(shelves.first)
        #expect(shelf.title == "New albums & singles")

        let album = try #require(shelf.items.first)
        #expect(album.kind == .album)
        #expect(album.title == "Some Album")
        #expect(album.browseId == "MPREb_xyz")
    }

    @Test("Parses the shelf header \"More\" button as a navigation action")
    func parsesShelfMoreButton() throws {
        let response = try JSONDecoder().decode(BrowseResponse.self, from: Data(fixture.utf8))
        let shelf = try #require(ExploreParser.parse(response).first)

        let button = try #require(shelf.buttons.first)
        #expect(button.title == "More")
        guard case .navigate(let destination) = button.action else {
            Issue.record("expected a navigate action, got \(button.action)")
            return
        }
        #expect(destination.browseId == "FEmusic_new_releases_albums")
        #expect(destination.kind == .playlist)
        #expect(destination.title == "New albums & singles")
    }

    @Test("A watch-endpoint header button parses as a play action")
    func parsesPlayAllButton() throws {
        let json = """
        {"contents":{"singleColumnBrowseResultsRenderer":{"tabs":[{"tabRenderer":{"content":{"sectionListRenderer":{"contents":[
          {"musicCarouselShelfRenderer":{
            "header":{"musicCarouselShelfBasicHeaderRenderer":{
              "title":{"runs":[{"text":"Quick picks"}]},
              "moreContentButton":{"buttonRenderer":{
                "text":{"runs":[{"text":"Play all"}]},
                "navigationEndpoint":{"watchEndpoint":{"videoId":"vid123","playlistId":"PL42"}}
              }}
            }},
            "contents":[
              {"musicResponsiveListItemRenderer":{
                "flexColumns":[{"musicResponsiveListItemFlexColumnRenderer":{"text":{"runs":[{"text":"Some Song"}]}}}],
                "playlistItemData":{"videoId":"vid123"}
              }}
            ]
          }}
        ]}}}}]}}}
        """
        let response = try JSONDecoder().decode(BrowseResponse.self, from: Data(json.utf8))
        let shelf = try #require(ExploreParser.parse(response).first)

        let button = try #require(shelf.buttons.first)
        #expect(button.title == "Play all")
        #expect(button.action == .play(videoId: "vid123", playlistId: "PL42"))
    }

    private func headerButton(_ endpoint: String) throws -> ShelfButton {
        let json = """
        {"contents":{"singleColumnBrowseResultsRenderer":{"tabs":[{"tabRenderer":{"content":{"sectionListRenderer":{"contents":[
          {"musicCarouselShelfRenderer":{
            "header":{"musicCarouselShelfBasicHeaderRenderer":{
              "title":{"runs":[{"text":"Shelf"}]},
              "moreContentButton":{"buttonRenderer":{
                "text":{"runs":[{"text":"Button"}]},
                "navigationEndpoint":\(endpoint)
              }}
            }},
            "contents":[
              {"musicResponsiveListItemRenderer":{
                "flexColumns":[{"musicResponsiveListItemFlexColumnRenderer":{"text":{"runs":[{"text":"Some Song"}]}}}],
                "playlistItemData":{"videoId":"vid123"}
              }}
            ]
          }}
        ]}}}}]}}}
        """
        let response = try JSONDecoder().decode(BrowseResponse.self, from: Data(json.utf8))
        return try #require(ExploreParser.parse(response).first?.buttons.first)
    }

    @Test("A watch-endpoint button with params and no playlist parses as a queue play (Song mixes)")
    func parsesParamsQueueButton() throws {
        let button = try headerButton(#"{"watchEndpoint":{"videoId":"vid123","params":"Kgt4bTJi"}}"#)
        #expect(button.action == .playQueue(videoId: "vid123", params: "Kgt4bTJi"))
    }

    @Test("A button to the library landing opens the Library section")
    func parsesLibraryButton() throws {
        let button = try headerButton(#"{"browseEndpoint":{"browseId":"FEmusic_library_landing","params":"ggMEgAKABw%3D%3D"}}"#)
        #expect(button.action == .openLibrary)
    }

    @Test("Chart rows parse their rank and trend arrow")
    func parsesChartRanks() throws {
        func row(_ rank: String, _ icon: String?) -> String {
            let iconJSON = icon.map { #","icon":{"iconType":"\#($0)"}"# } ?? ""
            return """
            {"musicResponsiveListItemRenderer":{
              "flexColumns":[{"musicResponsiveListItemFlexColumnRenderer":{"text":{"runs":[{"text":"Song \(rank)"}]}}}],
              "playlistItemData":{"videoId":"vid\(rank)"},
              "customIndexColumn":{"musicCustomIndexColumnRenderer":{"text":{"runs":[{"text":"\(rank)"}]}\(iconJSON)}}
            }}
            """
        }
        let rows = [
            row("1", "ARROW_DROP_UP"), row("2", "ARROW_DROP_DOWN"),
            row("3", "ARROW_CHART_NEUTRAL"), row("4", nil),
        ].joined(separator: ",")
        let json = """
        {"contents":{"singleColumnBrowseResultsRenderer":{"tabs":[{"tabRenderer":{"content":{"sectionListRenderer":{"contents":[
          {"musicCarouselShelfRenderer":{
            "header":{"musicCarouselShelfBasicHeaderRenderer":{"title":{"runs":[{"text":"Top songs"}]}}},
            "contents":[\(rows)]
          }}
        ]}}}}]}}}
        """
        let response = try JSONDecoder().decode(BrowseResponse.self, from: Data(json.utf8))
        let shelf = try #require(ExploreParser.parse(response).first)

        #expect(shelf.isRanked)
        #expect(shelf.gridRows == 4)
        #expect(shelf.items.map(\.chartRank) == [
            ChartRank(rank: "1", trend: .up),
            ChartRank(rank: "2", trend: .down),
            ChartRank(rank: "3", trend: .neutral),
            ChartRank(rank: "4", trend: nil),
        ])
    }

    @Test("Shelves without a rank column aren't ranked")
    func unrankedShelf() throws {
        let response = try JSONDecoder().decode(BrowseResponse.self, from: Data(fixture.utf8))
        let shelf = try #require(ExploreParser.parse(response).first)
        #expect(!shelf.isRanked)
    }

    @Test("An empty response yields no shelves")
    func emptyResponse() throws {
        let response = try JSONDecoder().decode(BrowseResponse.self, from: Data("{}".utf8))
        #expect(ExploreParser.parse(response).isEmpty)
    }
}

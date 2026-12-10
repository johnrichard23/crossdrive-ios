import DataLayer
import Foundation

/// The canned `GET /stories` pages and `GET /stories/{id}`: four stories, then
/// one older page.
extension SampleStub {
    static func pexels(_ id: Int, width: Int) -> String {
        "https://images.pexels.com/photos/\(id)/pexels-photo-\(id).jpeg?auto=compress&w=\(width)"
    }

    private static func photo(_ id: String, _ pexels: Int) -> String {
        #"{"id": "\#(id)", "kind": "photo", "hasConsent": true, "url": "\#(Self.pexels(pexels, width: 900))"}"#
    }

    private static let film = #"""
    {"id": "behia-film", "kind": "video", "hasConsent": true,
     "url": "https://www.facebook.com/profile.php?id=61555548324105",
     "thumbnailURL": "https://images.pexels.com/photos/1739842/pexels-photo-1739842.jpeg?auto=compress&w=900"}
    """#

    private static var behiaPhotos: String {
        [
            photo("b1", 1_739_842),
            photo("b2", 23_499_309),
            photo("b3", 13_011_294),
            photo("b4", 13_040_204),
        ]
        .joined(separator: ",")
    }

    static var storyPages: [[String]] {
        [[
            """
            {"id": "behia-story", "kind": "trip", "title": "Kwento ng Behia",
             "summary": "A weekend on Bagatao: songs in the chapel yard, meals with the families, \
            and a film the kids made themselves.",
             "byline": "The CrossDrive team, from the last trip to Behia",
             "publishedAt": "2026-11-20T08:00:00Z",
             "paragraphs": ["We left Magallanes before sunrise. By mid-morning the chapel yard was \
            full of kids learning songs, and the families had started cooking for everyone.",
              "After lunch we sat with the families and listened. The older kids showed us around \
            the island and told us what they hope for.",
              "On the last night the kids showed the film they made. Everyone stayed to watch it twice."],
             "quote": "Salamat, Behia.", "quoteCaption": "The last line of the film the kids made",
             "filmCredit": "Made by the youth of Behia.",
             "media": [\(behiaPhotos), \(film)],
             "nextTrip": {"id": "behia", "kind": "trip", "title": "Behia Mission Trip",
               "place": "Bagatao Island", "startsAt": "2026-12-11T22:00:00Z", "endsAt": "2026-12-14T10:00:00Z",
               "status": "open", "registeredCount": 22,
               "heroImageURL": "\(pexels(23_499_309, width: 600))"}}
            """,
            """
            {"id": "behia-film-story", "kind": "trip", "title": "The film from Behia",
             "summary": "Made by the youth of Behia.", "publishedAt": "2026-11-19T08:00:00Z",
             "media": [\(film)]}
            """,
            """
            {"id": "behia-photos", "kind": "trip", "title": "A day with the kids of Bagatao",
             "summary": "Shared with the families' consent", "publishedAt": "2026-11-18T08:00:00Z",
             "paragraphs": ["Placeholder: the kids met us at the shore and walked us to the chapel. \
            They sang the songs they learned last year and taught us two new ones.",
              "Placeholder: in the afternoon we played games and read Bible stories under the trees. \
            The parents asked us to come back before the school year starts."],
             "media": [\(behiaPhotos)]}
            """,
            """
            {"id": "conference", "kind": "conference", "title": "Crossdrive Missions Conference",
             "summary": "What we heard and brought back.", "publishedAt": "2026-10-02T08:00:00Z",
             "paragraphs": ["Placeholder: two days of talks from missionaries who serve in the \
            islands. We heard how the churches there started and what they need most this year.",
              "Placeholder: on the last day each team shared one thing to bring home. Most chose \
            to pray every week for one island and to visit it before the year ends."],
             "media": [\(photo("c1", 16_934_870)), \(photo("c2", 38_186_695)), \(photo("c3", 13_011_294))]}
            """,
        ], [
            """
            {"id": "camp-story", "kind": "camp", "title": "Young Missionaries Camp",
             "summary": "Three days of worship, teaching and games.", "publishedAt": "2026-03-01T08:00:00Z",
             "paragraphs": ["Placeholder: three days of worship, teaching and games for the youth \
            of four churches. Every morning started with songs, then a short talk and small groups.",
              "Placeholder: in the afternoons the campers played games by the beach and helped \
            cook dinner. On the last night many of them shared what God had shown them."],
             "media": [\(photo("y1", 33_714_873))]}
            """,
        ]]
    }

    /// Home's covers: the three stories after the latest.
    static var homeEarlierStoriesJSON: String {
        """
        [
          {"id": "behia-photos", "kind": "trip", "title": "A day with the kids of Bagatao",
           "imageURL": "\(pexels(1_739_842, width: 400))", "hasConsent": true},
          {"id": "conference", "kind": "conference", "title": "Crossdrive Missions Conference",
           "imageURL": "\(pexels(16_934_870, width: 400))", "hasConsent": true},
          {"id": "camp-story", "kind": "camp", "title": "Young Missionaries Camp",
           "imageURL": "\(pexels(33_714_873, width: 400))", "hasConsent": true}
        ]
        """
    }

    /// Any `GET` the main router does not know: the stories, else an empty object.
    static func otherGetReply(for endpoint: Endpoint) -> HTTPResponse {
        if endpoint.path == "me" {
            return profileReply(for: endpoint)
        }
        if endpoint.path == "stories" {
            return storiesReply(for: endpoint)
        }
        if endpoint.path.hasPrefix("stories/") {
            return storyReply(id: String(endpoint.path.dropFirst("stories/".count)))
        }
        return .json("{}")
    }

    /// `GET /stories`: the first page, or the second with `cursor=page-2`.
    static func storiesReply(for endpoint: Endpoint) -> HTTPResponse {
        let second = endpoint.query.contains { $0.name == "cursor" && $0.value == "page-2" }
        let items = storyPages[second ? 1 : 0].joined(separator: ",")
        let next = second ? "null" : #""page-2""#
        return .json(#"{"items": [\#(items)], "nextCursor": \#(next)}"#)
    }

    /// `GET /stories/{id}`; an unknown id is 404.
    static func storyReply(id: String) -> HTTPResponse {
        guard let story = storyPages.joined().first(where: { $0.contains(#""id": "\#(id)""#) })
        else { return .json("{}", status: 404) }
        return .json(story)
    }
}

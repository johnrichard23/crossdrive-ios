import Foundation

/// A story from a trip, camp or conference: words, photos and maybe a film.
/// Saved on the phone, so a story read once opens offline.
struct Story: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Hashable, Sendable {
        case trip
        case camp
        case conference

        /// The tag on the story.
        var tagLabel: String {
            switch self {
            case .trip: String(localized: "Mission trip")
            case .camp: String(localized: "Camp")
            case .conference: String(localized: "Conference")
            }
        }
    }

    /// How the list marks what a story holds.
    enum Mark: Hashable, Sendable {
        case none
        case video
        case photos(Int)
    }

    /// What tapping the story opens.
    enum Opening: Hashable, Sendable {
        /// The story page.
        case page
        /// A film with no words around it: the film itself.
        case film(URL)
        /// Photos with no words around them: the photo viewer.
        case photos
    }

    let id: String
    var kind: Kind?
    var title: String
    /// One or two lines for the list.
    var summary: String
    /// "The CrossDrive team, from the last trip to Behia".
    var byline: String?
    var publishedAt: Date
    var paragraphs: [String]
    var quote: String?
    /// "The last line of the film the kids made".
    var quoteCaption: String?
    /// "Made by the youth of Behia".
    var filmCredit: String?
    /// Only media the families agreed to show, in order.
    var media: [StoryMedia]
    /// The next trip to the same place, if there is one.
    var nextTrip: Event?

    var photos: [StoryMedia] {
        media.filter { $0.kind == .photo }
    }

    var film: StoryMedia? {
        media.first { $0.kind == .video }
    }

    /// The story's picture: its first photo, else the film's still.
    var coverURL: URL? {
        photos.first?.url ?? film?.thumbnailURL
    }

    /// One picture says nothing, so only a film or a set of photos is marked.
    var mark: Mark {
        if film != nil {
            return .video
        }
        return photos.count > 1 ? .photos(photos.count) : .none
    }

    var opening: Opening {
        guard paragraphs.isEmpty else { return .page }
        if let film {
            return .film(film.url)
        }
        return photos.isEmpty ? .page : .photos
    }

    /// "November 2026", for the tiles on Home.
    var monthLabel: String {
        publishedAt.formatted(.dateTime.month(.wide).year())
    }
}

/// A photo or a film in a story.
struct StoryMedia: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Hashable, Sendable {
        case photo
        case video
    }

    let id: String
    var kind: Kind
    /// The photo, or the film's page (opened in the system web view).
    var url: URL
    var thumbnailURL: URL?
    var caption: String?
}

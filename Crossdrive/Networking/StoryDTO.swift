/// What the server sends for a story. Every field is optional; `StoryMapper`
/// decides what to drop.
struct StoryDTO: Codable, Sendable {
    var id: String?
    /// `trip`, `camp` or `conference`.
    var kind: String?
    var title: String?
    var summary: String?
    var byline: String?
    /// ISO 8601, UTC.
    var publishedAt: String?
    var paragraphs: [String]?
    var quote: String?
    var quoteCaption: String?
    var filmCredit: String?
    var media: [MediaDTO]?
    var nextTrip: EventDTO?

    struct MediaDTO: Codable, Sendable {
        var id: String?
        /// `photo` or `video`.
        var kind: String?
        var url: String?
        var thumbnailURL: String?
        var caption: String?
        /// The family agreed to show it. Anything else is not shown.
        var hasConsent: Bool?
    }
}

/// One page of `GET /stories`.
struct StoryPageDTO: Codable, Sendable {
    var items: [StoryDTO]?
    var nextCursor: String?
}

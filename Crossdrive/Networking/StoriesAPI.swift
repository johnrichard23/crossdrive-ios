import DataLayer

/// One page of stories, newest first.
struct StoryPage: Equatable, Sendable {
    var stories: [Story]
    /// `nil` on the last page.
    var nextCursor: String?
    /// Read from the phone because there was no connection.
    var isSaved = false
}

/// The stories endpoints. Both are public.
struct StoriesAPI: Sendable {
    let client: any HTTPClient

    private let mapper = StoryMapper()

    /// `GET /stories?cursor=` (public): a page of whole stories, newest first,
    /// so a story opened from the list reads offline. Stories that can't be
    /// read are skipped rather than failing the page.
    func page(after cursor: String?) async throws -> StoryPage {
        let dto: StoryPageDTO = try await client.send(.get("stories", query: ["cursor": cursor]))
        return StoryPage(
            stories: mapper.models(from: dto.items ?? []),
            nextCursor: dto.nextCursor.flatMap { $0.isEmpty ? nil : $0 }
        )
    }

    /// `GET /stories/{id}` (public). A missing or unreadable story is
    /// `NetworkError.notFound`.
    func story(id: Story.ID) async throws -> Story {
        let dto: StoryDTO = try await client.send(
            .get("stories/\(MinistriesAPI.pathSegment(id))")
        )
        guard let story = mapper.model(from: dto) else { throw NetworkError.notFound(message: nil) }
        return story
    }
}

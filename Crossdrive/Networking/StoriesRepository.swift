import DataLayer
import Foundation

/// Stories, kept on the phone so the list and a story read once open offline.
/// Written for the app because `DataLayer.Repository` reads no page cursor.
struct StoriesRepository: Sendable {
    let api: StoriesAPI
    let store: any Store<Story>

    /// The newest page. Offline, the saved stories instead, with no next page.
    func firstPage() async throws -> StoryPage {
        do {
            let page = try await api.page(after: nil)
            // shortcut: a refresh drops saved copies of older stories that were
            // opened; keep them if people ask to reread those offline.
            try? await store.replaceAll(page.stories.map(Self.stored))
            return page
        } catch {
            guard error.isOffline else { throw error }
            // Stories opened one by one are saved in tap order, so sort.
            let saved = try await store.all().map(\.item)
                .sorted { $0.publishedAt > $1.publishedAt }
            guard !saved.isEmpty else { throw error }
            return StoryPage(stories: saved, nextCursor: nil, isSaved: true)
        }
    }

    /// A later page. Needs a connection.
    func page(after cursor: String) async throws -> StoryPage {
        let page = try await api.page(after: cursor)
        try? await store.save(page.stories.map(Self.stored))
        return page
    }

    /// One story, and whether it is the saved copy. Offline, the saved copy;
    /// gone from the server, the saved copy is deleted too.
    func story(id: Story.ID) async throws -> (story: Story, isSaved: Bool) {
        do {
            let story = try await api.story(id: id)
            try? await store.save([Self.stored(story)])
            return (story, false)
        } catch {
            if case .notFound = error as? NetworkError {
                try? await store.delete(ids: [id])
                throw error
            }
            guard error.isOffline, let saved = try await store.item(id: id) else { throw error }
            return (saved.item, true)
        }
    }

    private static func stored(_ story: Story) -> Stored<Story> {
        Stored(id: story.id, item: story, fetchedAt: .now)
    }
}

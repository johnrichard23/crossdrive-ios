@testable import Crossdrive
import DataLayer
import XCTest

@MainActor
final class StoryViewModelTests: XCTestCase {
    private func makeViewModel(
        id: String = "behia-story",
        store: InMemoryStore<Story> = InMemoryStore(),
        _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
    ) -> StoryViewModel {
        let api = StoriesAPI(client: StubHTTPClient(handler))
        return StoryViewModel(
            repository: StoriesRepository(api: api, store: store),
            storyID: id,
            imageLoader: FakeImageLoader(),
            mediaDeadline: {}
        )
    }

    func testLoad_WhenStoryIsGone_ShouldBeUnavailable() async {
        // Arrange
        let viewModel = makeViewModel(id: "taken-down", SampleStub.handle)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertTrue(viewModel.isUnavailable)
    }

    func testLoad_WhenOfflineWithASavedCopy_ShouldShowIt() async throws {
        // Arrange: the list was read once, then the signal went.
        let store = InMemoryStore<Story>()
        let online = StoriesRepository(
            api: StoriesAPI(client: StubHTTPClient(SampleStub.handle)), store: store
        )
        _ = try await online.firstPage()
        let viewModel = makeViewModel(store: store) { _ in throw NetworkError.noConnection }

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.title, "Kwento ng Behia")
    }

    func testLoad_WhenOfflineWithoutOne_ShouldBeOffline() async {
        // Arrange
        let viewModel = makeViewModel { _ in throw NetworkError.noConnection }

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state, .offline)
        XCTAssertFalse(viewModel.isUnavailable)
    }

    func testLoad_WhenARefreshFails_ShouldKeepTheStory() async {
        // Arrange
        let calls = Counter()
        let viewModel = makeViewModel { endpoint in
            guard calls.next() == 1 else { return .json("{}", status: 500) }
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load()

        // Act
        await viewModel.load(forceReload: true)

        // Assert
        XCTAssertEqual(viewModel.state.value?.title, "Kwento ng Behia")
        XCTAssertNotNil(viewModel.toast)
    }

    func testLoad_WhenARefreshDropsThePhoto_ShouldForgetTheOldOne() async {
        // Arrange: the second reply has no photo, as when consent is withdrawn.
        let calls = Counter()
        let viewModel = makeViewModel { endpoint in
            guard calls.next() == 1 else {
                return .json(
                    #"{"id": "behia-story", "title": "T", "publishedAt": "2026-11-20T08:00:00Z"}"#
                )
            }
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load(heroPixels: 10)
        XCTAssertNotNil(viewModel.heroImage)

        // Act
        await viewModel.load(heroPixels: 10, forceReload: true)

        // Assert
        XCTAssertNil(viewModel.heroImage)
    }

    func testConnectionRestored_WhenShowingASavedCopy_ShouldFetchAgain() async throws {
        // Arrange: the story was saved, then opened offline, then the signal came back.
        let store = InMemoryStore<Story>()
        let online = StoriesRepository(
            api: StoriesAPI(client: StubHTTPClient(SampleStub.handle)), store: store
        )
        _ = try await online.firstPage()
        let calls = Counter()
        let viewModel = makeViewModel(store: store) { _ in
            guard calls.next() > 1 else { throw NetworkError.noConnection }
            return .json(
                #"{"id": "behia-story", "title": "Updated", "publishedAt": "2026-11-20T08:00:00Z"}"#
            )
        }
        await viewModel.load()

        // Act
        await viewModel.connectionRestored()

        // Assert
        XCTAssertEqual(viewModel.state.value?.title, "Updated")
    }

    func testConnectionRestored_WhenRereadingASavedCopyFails_ShouldStayQuiet() async throws {
        // Arrange: the story was saved, opened offline, then the server fails.
        let store = InMemoryStore<Story>()
        let online = StoriesRepository(
            api: StoriesAPI(client: StubHTTPClient(SampleStub.handle)), store: store
        )
        _ = try await online.firstPage()
        let calls = Counter()
        let viewModel = makeViewModel(store: store) { _ in
            guard calls.next() > 1 else { throw NetworkError.noConnection }
            return .json("{}", status: 500)
        }
        await viewModel.load()

        // Act
        await viewModel.connectionRestored()

        // Assert
        XCTAssertNil(viewModel.toast)
        XCTAssertNotNil(viewModel.state.value)
    }
}

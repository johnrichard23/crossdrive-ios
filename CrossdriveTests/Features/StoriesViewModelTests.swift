@testable import Crossdrive
import DataLayer
import XCTest

@MainActor
final class StoriesViewModelTests: XCTestCase {
    private func makeViewModel(
        _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
    ) -> StoriesViewModel {
        let api = StoriesAPI(client: StubHTTPClient(handler))
        return StoriesViewModel(
            repository: StoriesRepository(api: api, store: InMemoryStore()),
            imageLoader: FakeImageLoader(),
            mediaDeadline: {}
        )
    }

    private nonisolated static func isSecondPage(_ endpoint: Endpoint) -> Bool {
        endpoint.query.contains { $0.name == "cursor" }
    }

    func testLoad_WhenServerReturnsStories_ShouldKeepTheOrder() async {
        // Arrange
        let viewModel = makeViewModel(SampleStub.handle)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(
            viewModel.state.value?.map(\.id),
            ["behia-story", "behia-film-story", "behia-photos", "conference"]
        )
        XCTAssertTrue(viewModel.hasMore)
    }

    func testLoad_WhenHomeWasRefreshed_ShouldReadTheListAgain() async {
        // Arrange
        let calls = Counter()
        let viewModel = makeViewModel { endpoint in
            _ = calls.next()
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load()
        viewModel.homeRefreshed()

        // Act
        await viewModel.load()
        await viewModel.load()

        // Assert
        XCTAssertEqual(calls.next(), 3)
    }

    func testLoadMore_WhenThereIsANextPage_ShouldAppendIt() async {
        // Arrange
        let viewModel = makeViewModel(SampleStub.handle)
        await viewModel.load()

        // Act
        await viewModel.loadMore()

        // Assert
        XCTAssertEqual(viewModel.state.value?.last?.id, "camp-story")
        XCTAssertFalse(viewModel.hasMore)
    }

    func testLoadMore_WhenAlreadyLoading_ShouldAskOnce() async {
        // Arrange
        let gate = Gate()
        let pageTwoCalls = Counter()
        let viewModel = makeViewModel { endpoint in
            if Self.isSecondPage(endpoint) {
                _ = pageTwoCalls.next()
                await gate.wait()
            }
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load()

        // Act
        async let first: Void = viewModel.loadMore()
        async let second: Void = viewModel.loadMore()
        await gate.open()
        _ = await (first, second)

        // Assert
        XCTAssertEqual(pageTwoCalls.next(), 2)
        XCTAssertEqual(viewModel.state.value?.count, 5)
    }

    func testLoadMore_WhenARefreshStartedMeanwhile_ShouldDropTheOldPage() async {
        // Arrange
        let started = Gate()
        let gate = Gate()
        let viewModel = makeViewModel { endpoint in
            if Self.isSecondPage(endpoint) {
                await started.open()
                await gate.wait()
            }
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load()

        // Act: the next page is in flight when the refresh runs.
        let more = Task { await viewModel.loadMore() }
        await started.wait()
        await viewModel.load(forceReload: true)
        await gate.open()
        await more.value

        // Assert
        XCTAssertEqual(viewModel.state.value?.count, 4)
    }

    func testLoadMore_WhenItFails_ShouldKeepTheListAndAllowRetry() async {
        // Arrange
        let failures = Counter()
        let viewModel = makeViewModel { endpoint in
            if Self.isSecondPage(endpoint), failures.next() == 1 {
                throw NetworkError.noConnection
            }
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load()
        await viewModel.loadMore()

        // Act
        await viewModel.loadMore()

        // Assert
        XCTAssertEqual(viewModel.state.value?.count, 5)
    }

    func testLoad_WhenOfflineWithNothingSaved_ShouldBeOffline() async {
        // Arrange
        let viewModel = makeViewModel { _ in throw NetworkError.noConnection }

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state, .offline)
    }

    func testLoadMore_WhenItFails_ShouldSayItFailed() async {
        // Arrange
        let viewModel = makeViewModel { endpoint in
            if Self.isSecondPage(endpoint) {
                throw NetworkError.timeout
            }
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load()

        // Act
        await viewModel.loadMore()

        // Assert
        XCTAssertTrue(viewModel.loadMoreFailed)
    }

    func testPageRequest_WhenTheListIsRefreshed_ShouldChange() async {
        // Arrange
        let viewModel = makeViewModel(SampleStub.handle)
        await viewModel.load()
        let before = viewModel.pageRequest

        // Act
        await viewModel.load(forceReload: true)

        // Assert
        XCTAssertNotEqual(viewModel.pageRequest, before)
    }

    func testConnectionRestored_WhenShowingTheSavedList_ShouldFetchAgain() async {
        // Arrange: online once, offline on refresh, then online again.
        let calls = Counter()
        let viewModel = makeViewModel { endpoint in
            if calls.next() == 2 {
                throw NetworkError.noConnection
            }
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load()
        await viewModel.load(forceReload: true)
        XCTAssertFalse(viewModel.hasMore)

        // Act
        await viewModel.connectionRestored()

        // Assert
        XCTAssertTrue(viewModel.hasMore)
    }

    func testPageRequest_WhenARefreshFails_ShouldChange() async {
        // Arrange: a next page in flight is dropped when a refresh begins.
        let calls = Counter()
        let viewModel = makeViewModel { endpoint in
            if !Self.isSecondPage(endpoint), calls.next() > 1 {
                return .json("{}", status: 500)
            }
            return try await SampleStub.handle(endpoint)
        }
        await viewModel.load()
        let before = viewModel.pageRequest

        // Act
        await viewModel.load(forceReload: true)

        // Assert
        XCTAssertNotEqual(viewModel.pageRequest, before)
        XCTAssertNotNil(viewModel.toast)
    }

    func testConnectionRestored_WhenRereadingTheSavedListFails_ShouldStayQuiet() async {
        // Arrange: online once, offline on refresh, then the server fails.
        let calls = Counter()
        let viewModel = makeViewModel { endpoint in
            switch calls.next() {
            case 1: return try await SampleStub.handle(endpoint)
            case 2: throw NetworkError.noConnection
            default: return .json("{}", status: 500)
            }
        }
        await viewModel.load()
        await viewModel.load(forceReload: true)

        // Act
        await viewModel.connectionRestored()

        // Assert
        XCTAssertNil(viewModel.toast)
        XCTAssertNotNil(viewModel.state.value)
    }
}

@testable import Crossdrive
import DataLayer
import XCTest

final class StoriesRepositoryTests: XCTestCase {
    private func makeRepository(
        _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
    ) -> (StoriesRepository, InMemoryStore<Story>) {
        let store = InMemoryStore<Story>()
        let api = StoriesAPI(client: StubHTTPClient(handler))
        return (StoriesRepository(api: api, store: store), store)
    }

    func testFirstPage_WhenOnline_ShouldMapTheStories() async throws {
        // Arrange
        let (repository, _) = makeRepository(SampleStub.handle)

        // Act
        let page = try await repository.firstPage()

        // Assert
        XCTAssertEqual(page.stories.map(\.mark), [.video, .video, .photos(4), .photos(3)])
        XCTAssertEqual(page.nextCursor, "page-2")
    }

    func testFirstPage_WhenOfflineAfterALoad_ShouldReturnTheSavedStories() async throws {
        // Arrange: the first call reaches the server, the second has no signal.
        let calls = Counter()
        let (repository, _) = makeRepository { endpoint in
            guard calls.next() == 1 else { throw NetworkError.noConnection }
            return try await SampleStub.handle(endpoint)
        }
        _ = try await repository.firstPage()

        // Act
        let page = try await repository.firstPage()

        // Assert
        XCTAssertEqual(page.stories.count, 4)
        XCTAssertNil(page.nextCursor)
    }

    func testFirstPage_WhenOfflineWithNothingSaved_ShouldThrow() async {
        // Arrange
        let (repository, _) = makeRepository { _ in throw NetworkError.noConnection }

        // Act
        do {
            _ = try await repository.firstPage()
            XCTFail("Expected the offline error")
        } catch {
            // Assert
            XCTAssertEqual(error as? NetworkError, .noConnection)
        }
    }

    func testStory_WhenGoneFromTheServer_ShouldDeleteTheSavedCopyAndThrow() async throws {
        // Arrange
        let calls = Counter()
        let (repository, store) = makeRepository { endpoint in
            guard calls.next() == 1 else { return .json("{}", status: 404) }
            return try await SampleStub.handle(endpoint)
        }
        _ = try await repository.firstPage()

        // Act
        do {
            _ = try await repository.story(id: "conference")
            XCTFail("Expected not found")
        } catch {
            // Assert
            let saved = await store.item(id: "conference")
            XCTAssertNil(saved)
        }
    }

    func testFirstPage_WhenOffline_ShouldListTheNewestFirst() async throws {
        // Arrange: an older story was opened before a newer one.
        let calls = Counter()
        let (repository, _) = makeRepository { endpoint in
            guard calls.next() <= 2 else { throw NetworkError.noConnection }
            return try await SampleStub.handle(endpoint)
        }
        _ = try await repository.story(id: "conference")
        _ = try await repository.story(id: "behia-story")

        // Act
        let page = try await repository.firstPage()

        // Assert
        XCTAssertEqual(page.stories.map(\.id), ["behia-story", "conference"])
    }
}

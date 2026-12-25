@testable import Crossdrive
import DataLayer
import XCTest

final class MyTripsRepositoryTests: XCTestCase {
    func testAll_WhenOfflineAfterALoad_ShouldReturnTheSavedTrips() async throws {
        // Arrange: the first call reaches the server, the second has no signal.
        let calls = Counter()
        let client = StubHTTPClient { endpoint in
            guard calls.next() == 1 else { throw NetworkError.noConnection }
            return try await SampleStub.handle(endpoint)
        }
        let container = DependencyContainer.preview(client: client)
        _ = try await container.myTrips.all()

        // Act
        let trips = try await container.myTrips.all()

        // Assert
        XCTAssertEqual(
            trips.map(\.id),
            ["behia-2025", "behia-going", "bulan", "camp-feb", "sorsogon"]
        )
    }

    func testSignOut_WhenTripsAreSaved_ShouldEmptyTheStore() async throws {
        // Arrange
        let container = DependencyContainer.preview()
        _ = try await container.myTrips.all()

        // Act
        await container.signOut()

        // Assert
        let saved = try await container.myTripsStore.all()
        XCTAssertEqual(saved.count, 0)
    }

    func testClearSavedData_WhenTripsAreStillLoading_ShouldNotSaveThemAfterwards() async throws {
        // Arrange: the trips are on their way, and arrive only once `released`.
        let started = Gate()
        let released = Gate()
        let client = StubHTTPClient { endpoint in
            await started.open()
            await released.wait()
            try Task.checkCancellation() // as URLSession does
            return try await SampleStub.handle(endpoint)
        }
        let container = DependencyContainer.preview(client: client)
        let load = Task { try await container.myTrips.all() }
        await started.wait()

        // Act
        await container.clearSavedData()
        await released.open()
        _ = await load.result

        // Assert
        let saved = try await container.myTripsStore.all()
        XCTAssertEqual(saved.count, 0, "the next person on this phone would see them")
    }
}

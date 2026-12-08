@testable import Crossdrive
import DataLayer
import XCTest

@MainActor
final class MyTripsViewModelTests: XCTestCase {
    func testLoad_WhenTripsReturn_ShouldSortSoonestFirstAndDropEnded() async throws {
        // Arrange: Jan 1 2027, after Behia ended.
        let now = try Date("2027-01-01T09:00:00+08:00", strategy: .iso8601)
        let viewModel = makeViewModel(now: now)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.upcoming.map(\.id), ["bulan", "camp-feb", "sorsogon"])
        XCTAssertEqual(viewModel.state.value?.past.map(\.id), ["behia-going", "behia-2025"])
    }

    func testAll_WhenOnlyPastTrips_ShouldStillListThem() async throws {
        // Arrange: Profile reads `all`, and everything here has ended.
        let trips = try await MyTripsAPI(client: StubHTTPClient(SampleStub.handle)).trips()
        let past = trips.filter { $0.id == "behia-2025" }

        // Act
        let list = MyTripsList(upcoming: [], past: past)

        // Assert
        XCTAssertEqual(list.all.map(\.id), ["behia-2025"])
    }

    func testLoad_WhenAGoingTripEndedAnHourAgo_ShouldListItUnderPast() async throws {
        // Arrange
        let now = try Date("2026-12-14T19:00:00+08:00", strategy: .iso8601)
        let viewModel = makeViewModel(client: behia(status: "going"), now: now)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.upcoming, [])
        XCTAssertEqual(viewModel.state.value?.past.map(\.id), ["behia"])
    }

    func testLoad_WhenATripEndsInAnHour_ShouldListItUnderUpcoming() async throws {
        // Arrange
        let now = try Date("2026-12-14T17:00:00+08:00", strategy: .iso8601)
        let viewModel = makeViewModel(client: behia(status: "going"), now: now)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.upcoming.map(\.id), ["behia"])
        XCTAssertEqual(viewModel.state.value?.past, [])
    }

    func testLoad_WhenACancelledTripEnded_ShouldDropIt() async throws {
        // Arrange
        let now = try Date("2026-12-14T19:00:00+08:00", strategy: .iso8601)
        let viewModel = makeViewModel(client: behia(status: "cancelled"), now: now)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value, MyTripsList(upcoming: [], past: []))
    }

    func testLoad_WhenACancelledTripIsAhead_ShouldListItUnderUpcoming() async throws {
        // Arrange
        let now = try Date("2026-12-01T08:00:00+08:00", strategy: .iso8601)
        let viewModel = makeViewModel(client: behia(status: "cancelled"), now: now)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.upcoming.map(\.status), [.cancelled])
    }

    func testLoad_WhenAPendingTripEnded_ShouldDropIt() async throws {
        // Arrange
        let now = try Date("2026-12-14T19:00:00+08:00", strategy: .iso8601)
        let viewModel = makeViewModel(client: behia(status: "pending"), now: now)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value, MyTripsList(upcoming: [], past: []))
    }

    func testLoad_WhenATripEndedSinceTheLastLoad_ShouldMoveItWithoutAskingAgain() async throws {
        // Arrange
        var now = try Date("2026-12-14T17:00:00+08:00", strategy: .iso8601)
        let client = behia(status: "going")
        let container = DependencyContainer.preview(client: client)
        let viewModel = MyTripsViewModel(
            repository: container.myTrips,
            isSignedIn: { true },
            now: { now }
        )
        await viewModel.load()
        let requests = client.requests.count

        // Act
        now = now.addingTimeInterval(2 * 60 * 60)
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.upcoming, [])
        XCTAssertEqual(viewModel.state.value?.past.map(\.id), ["behia"])
        XCTAssertEqual(client.requests.count, requests)
    }

    func testStatus_WhenTheEventIsJoined_ShouldGiveItsStatus() async {
        // Arrange
        let viewModel = makeViewModel(now: Date(timeIntervalSince1970: 1_790_000_000))
        await viewModel.load()

        // Act
        let statuses = ["behia-going", "bulan", "camp-feb", "not-joined"].map(viewModel.status(of:))

        // Assert
        XCTAssertEqual(statuses, [.going, .waitlisted, .pending, nil])
    }

    func testLoad_WhenSignedOutWhileLoading_ShouldNotShowTheOldTrips() async {
        // Arrange: the first load waits for the server; the person signs out meanwhile.
        let started = Gate()
        let release = Gate()
        let client = StubHTTPClient { endpoint in
            await started.open()
            await release.wait()
            return try await SampleStub.handle(endpoint)
        }
        var signedIn = true
        let container = DependencyContainer.preview(client: client)
        let viewModel = MyTripsViewModel(repository: container.myTrips, isSignedIn: { signedIn })
        let first = Task { await viewModel.load() }
        await started.wait()

        // Act
        signedIn = false
        await viewModel.load(forceReload: true)
        await release.open()
        await first.value

        // Assert
        XCTAssertEqual(viewModel.state.value?.isEmpty, true)
    }

    func testLoad_WhenGuest_ShouldNotCallTheServer() async {
        // Arrange
        let client = StubHTTPClient(SampleStub.handle)
        let viewModel = makeViewModel(client: client, isSignedIn: false)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(client.requests.count, 0)
        XCTAssertEqual(viewModel.state.value?.isEmpty, true)
    }

    func testLoad_WhenOfflineWithNothingSaved_ShouldShowOffline() async {
        // Arrange
        let client = StubHTTPClient { _ in throw NetworkError.noConnection }
        let viewModel = makeViewModel(client: client)

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state, .offline)
    }

    private func behia(status: String) -> StubHTTPClient {
        let json = "[\(MyTripMapperTests.behia.replacingOccurrences(of: "\"going\"", with: "\"\(status)\""))]"
        return StubHTTPClient { _ in .json(json) }
    }

    private func makeViewModel(
        client: StubHTTPClient = StubHTTPClient(SampleStub.handle),
        isSignedIn: Bool = true,
        now: Date = Date(timeIntervalSince1970: 1_790_000_000)
    ) -> MyTripsViewModel {
        let container = DependencyContainer.preview(client: client)
        return MyTripsViewModel(
            repository: container.myTrips,
            isSignedIn: { isSignedIn },
            now: { now }
        )
    }
}

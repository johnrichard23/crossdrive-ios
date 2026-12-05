@testable import Crossdrive
import DataLayer
import DesignSystem
import XCTest

private let homeJSON = SampleStub.homeJSON()
/// Home without the story tiles, for the tests that count the two large photos.
private let twoPhotoJSON = homeJSON.replacingOccurrences(of: "\"earlierStories\"", with: "\"none\"")

@MainActor
final class HomeViewModelTests: XCTestCase {
    func testLoad_WhenServerReturnsHome_ShouldBeLoaded() async {
        // Arrange
        let (viewModel, _) = makeViewModel { _ in .json(homeJSON) }

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.trip?.event.id, "behia")
    }

    func testLoad_WhenServerReturnsNothing_ShouldBeLoadedAndEmpty() async {
        // Arrange
        let (viewModel, _) = makeViewModel { _ in .json("{}") }

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state, .loaded(HomeSummary()))
    }

    func testLoad_WhenServerFails_ShouldBeFailedWithPlainMessage() async {
        // Arrange
        let (viewModel, _) = makeViewModel { _ in .json("{}", status: 500) }

        // Act
        await viewModel.load()

        // Assert
        let expected = NetworkError.server(status: 500, message: nil).userMessage
        XCTAssertEqual(viewModel.state, .failed(expected))
    }

    func testLoad_WhenOffline_ShouldBeOffline() async {
        // Arrange
        let (viewModel, _) = makeViewModel { _ in throw NetworkError.noConnection }

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state, .offline)
    }

    func testLoad_WhenAlreadyLoaded_ShouldNotAskAgain() async {
        // Arrange
        let (viewModel, client) = makeViewModel { _ in .json(homeJSON) }
        await viewModel.load()

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(client.requests.count, 1)
    }

    func testLoad_WhenRefreshFails_ShouldKeepTheContentAndShowAToast() async {
        // Arrange
        let calls = Counter()
        let (viewModel, _) = makeViewModel { _ in
            if calls.next() == 1 {
                return .json(homeJSON)
            }
            throw NetworkError.noConnection
        }
        await viewModel.load()

        // Act
        await viewModel.load(forceReload: true)

        // Assert
        XCTAssertEqual(viewModel.state.value?.trip?.event.id, "behia")
        XCTAssertNotNil(viewModel.toast)
    }

    func testLoad_WhenAnOlderLoadFinishesLast_ShouldKeepTheNewerResult() async {
        // Arrange: the first request waits; the second answers at once.
        let started = Gate()
        let release = Gate()
        let calls = Counter()
        let (viewModel, _) = makeViewModel { _ in
            if calls.next() == 1 {
                await started.open()
                await release.wait()
                return .json(SampleStub.homeJSON().replacingOccurrences(of: "behia", with: "old"))
            }
            return .json(SampleStub.homeJSON().replacingOccurrences(of: "behia", with: "new"))
        }
        let first = Task { await viewModel.load() }
        await started.wait()

        // Act
        await viewModel.load(forceReload: true)
        await release.open()
        await first.value

        // Assert
        XCTAssertEqual(viewModel.state.value?.trip?.event.id, "new")
    }

    func testConnectionRestored_WhenHomeFailedOffline_ShouldLoadItAgain() async {
        // Arrange
        let calls = Counter()
        let (viewModel, _) = makeViewModel { _ in
            if calls.next() == 1 {
                throw NetworkError.noConnection
            }
            return .json(homeJSON)
        }
        await viewModel.load()

        // Act
        await viewModel.connectionRestored()

        // Assert
        XCTAssertEqual(viewModel.state.value?.trip?.event.id, "behia")
    }

    func testLoad_WhenMediaIsGiven_ShouldHoldTheLoadingStateUntilPhotosAreReady() async {
        // Arrange
        let release = Gate()
        let client = StubHTTPClient { _ in .json(homeJSON) }
        let viewModel = HomeViewModel(
            api: HomeAPI(client: client),
            eventsAPI: EventsAPI(client: client),
            imageLoader: FakeImageLoader(beforeReturning: { await release.wait() }),
            snapshotter: FakeSnapshotter(),
            mediaDeadline: { try? await Task.sleep(for: .seconds(60)) }
        )
        let media = HomeViewModel.MediaLayout(
            tripSize: CGSize(width: 10, height: 10),
            storySize: CGSize(width: 10, height: 10),
            scale: 1
        )

        // Act
        let task = Task { await viewModel.load(media: media) }
        await Task.yield()
        let whileWaiting = viewModel.state
        await release.open()
        await task.value

        // Assert
        XCTAssertEqual(whileWaiting, .loading)
        XCTAssertNotNil(viewModel.state.value)
        XCTAssertNotNil(viewModel.tripImage)
        XCTAssertNotNil(viewModel.storyImage)
    }

    func testLoad_WhenMediaIsGiven_ShouldHaveTheStoryTilePhotosReady() async {
        // Arrange
        let (viewModel, _) = makeViewModel { _ in .json(homeJSON) }
        let size = CGSize(width: 10, height: 10)

        // Act
        await viewModel.load(media: .init(tripSize: size, storySize: size, scale: 1))

        // Assert
        XCTAssertEqual(
            viewModel.state.value?.earlierStories.compactMap(\.imageURL)
                .filter { viewModel.tileImages[$0] != nil }.count,
            3
        )
    }

    func testCoverSize_WhenTextIsRegularOrLarge_ShouldBeOneCoverOrTheWholeRow() {
        // Arrange
        let size = CGSize(width: 10, height: 10)
        var media = HomeViewModel.MediaLayout(
            tripSize: size,
            storySize: size,
            scale: 1,
            tileRowWidth: 300
        )

        // Act
        let regular = media.coverSize
        media.stacksTiles = true

        // Assert
        XCTAssertEqual(regular, CGSize(width: 160, height: 220))
        XCTAssertEqual(media.coverSize, CGSize(width: 300, height: 220))
    }

    func testCoverDecodeSize_WhenTheCoverIsTall_ShouldFitALandscapePhotoFillingIt() {
        // Arrange
        let size = CGSize(width: 10, height: 10)
        let media = HomeViewModel.MediaLayout(tripSize: size, storySize: size, scale: 1)

        // Act
        let decodeSize = media.coverDecodeSize

        // Assert
        XCTAssertEqual(decodeSize, CGSize(width: 330, height: 220))
    }

    func testLoad_WhenPhotosAreTooSlow_ShouldShowTheScreenAtTheDeadline() async {
        // Arrange
        let never = Gate()
        let client = StubHTTPClient { _ in .json(homeJSON) }
        let viewModel = HomeViewModel(
            api: HomeAPI(client: client),
            eventsAPI: EventsAPI(client: client),
            imageLoader: FakeImageLoader(beforeReturning: { await never.wait() }),
            snapshotter: FakeSnapshotter(),
            mediaDeadline: {}
        )
        let media = HomeViewModel.MediaLayout(
            tripSize: CGSize(width: 10, height: 10),
            storySize: CGSize(width: 10, height: 10),
            scale: 1
        )

        // Act
        let task = Task { await viewModel.load(media: media) }
        while viewModel.state.value == nil {
            await Task.yield()
        }
        task.cancel()

        // Assert
        XCTAssertNil(viewModel.tripImage)
        XCTAssertNotNil(viewModel.state.value)
    }

    func testLoad_WhenARefreshChangesThePhoto_ShouldDropTheOldPhotoAtOnce() async {
        // Arrange: the first load is quick; later photo loads wait.
        let calls = Counter()
        let hold = Gate()
        let replies = Counter()
        let client = StubHTTPClient { _ in
            if replies.next() == 1 {
                return .json(twoPhotoJSON)
            }
            return .json(twoPhotoJSON.replacingOccurrences(of: "23499309", with: "11111111"))
        }
        let viewModel = HomeViewModel(
            api: HomeAPI(client: client),
            eventsAPI: EventsAPI(client: client),
            imageLoader: FakeImageLoader(beforeReturning: {
                if calls.next() > 2 {
                    await hold.wait()
                }
            }),
            snapshotter: FakeSnapshotter(),
            mediaDeadline: { try? await Task.sleep(for: .seconds(60)) }
        )
        let media = HomeViewModel.MediaLayout(
            tripSize: CGSize(width: 10, height: 10),
            storySize: CGSize(width: 10, height: 10),
            scale: 1
        )
        await viewModel.load(media: media)
        XCTAssertNotNil(viewModel.tripImage)

        // Act
        let refresh = Task { await viewModel.load(media: media, forceReload: true) }
        func hasRefreshed() -> Bool {
            let url = viewModel.state.value?.trip?.event.heroImageURL
            return url?.absoluteString.contains("11111111") == true
        }
        while !hasRefreshed() {
            await Task.yield()
        }
        let whileWaiting = viewModel.tripImage
        await hold.open()
        await refresh.value

        // Assert
        XCTAssertNil(whileWaiting)
        XCTAssertNotNil(viewModel.tripImage)
    }

    func testRefreshImages_WhenAnOlderSizeFinishesLast_ShouldKeepTheNewerSizesPhoto() async {
        // Arrange: the first load is quick; the photos for the first new size wait.
        let calls = Counter()
        let started = Recorder<Int>()
        let hold = Gate()
        let client = StubHTTPClient { _ in .json(twoPhotoJSON) }
        let viewModel = HomeViewModel(
            api: HomeAPI(client: client),
            eventsAPI: EventsAPI(client: client),
            imageLoader: FakeImageLoader(beforeReturning: {
                let call = calls.next()
                started.add(call)
                if call == 3 || call == 4 {
                    await hold.wait()
                }
            }),
            snapshotter: FakeSnapshotter(),
            mediaDeadline: { try? await Task.sleep(for: .seconds(60)) }
        )
        func media(_ side: CGFloat) -> HomeViewModel.MediaLayout {
            let size = CGSize(width: side, height: side)
            return HomeViewModel.MediaLayout(tripSize: size, storySize: size, scale: 1)
        }
        await viewModel.load(media: media(10))

        // Act: resize to 20 (slow), then to 30 (quick); the 20 photos land last.
        let older = Task { await viewModel.refreshImages(media: media(20)) }
        while started.values.count < 4 {
            await Task.yield()
        }
        await viewModel.refreshImages(media: media(30))
        await hold.open()
        await older.value

        // Assert
        XCTAssertEqual(viewModel.tripImage?.size.width, 30)
        XCTAssertEqual(viewModel.storyImage?.size.width, 30)
    }

    private func makeViewModel(
        _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
    ) -> (HomeViewModel, StubHTTPClient) {
        let client = StubHTTPClient(handler)
        let viewModel = HomeViewModel(
            api: HomeAPI(client: client),
            eventsAPI: EventsAPI(client: client),
            imageLoader: FakeImageLoader(),
            snapshotter: FakeSnapshotter(),
            mediaDeadline: { try? await Task.sleep(for: .seconds(60)) }
        )
        return (viewModel, client)
    }
}

@MainActor
final class HomeDetailModelsTests: XCTestCase {
    func testDetailViewModel_WhenAskedTwiceForOneTrip_ShouldReturnTheSameOne() {
        // Arrange
        let viewModel = makeViewModel()

        // Act
        let first = viewModel.detailViewModel(for: "behia")
        let second = viewModel.detailViewModel(for: "behia")

        // Assert
        XCTAssertTrue(first === second)
    }

    func testOpenTripsChanged_WhenATripLeavesTheStack_ShouldFreeItsViewModel() {
        // Arrange
        let viewModel = makeViewModel()
        weak var weakDetail: EventDetailViewModel?
        autoreleasepool { weakDetail = viewModel.detailViewModel(for: "behia") }

        // Act
        viewModel.openTripsChanged(to: [])

        // Assert
        XCTAssertNil(weakDetail)
    }

    private func makeViewModel() -> HomeViewModel {
        let client = StubHTTPClient { _ in .json("{}") }
        return HomeViewModel(
            api: HomeAPI(client: client),
            eventsAPI: EventsAPI(client: client),
            imageLoader: FakeImageLoader(),
            snapshotter: FakeSnapshotter()
        )
    }
}

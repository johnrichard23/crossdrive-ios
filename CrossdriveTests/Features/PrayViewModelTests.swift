@testable import Crossdrive
import DataLayer
import XCTest

private let feedJSON = """
{
  "today": {"id": "t1", "body": "Safe seas for the boat to Bagatao.", "prayedCount": 48,
            "tag": "For the Behia trip"},
  "nation": {"id": "n1", "name": "Tausug", "country": "Philippines", "population": 1300000,
             "percentEvangelical": 0.1, "photoURL": "https://example.com/tausug.jpg",
             "photoLicensed": false, "photoCredit": "Anonymous",
             "readMoreURL": "https://joshuaproject.net/people_groups/15394/RP", "prayedCount": 12},
  "requests": [
    {"id": "r1", "body": "Older request.", "prayedCount": 3, "postedAt": "2026-11-20T02:00:00Z"},
    {"id": "", "body": "No id, dropped."},
    {"id": "r2", "body": "Newer request.", "prayedCount": 31, "tag": "Gatbo",
     "postedAt": "2026-11-29T02:00:00Z"}
  ]
}
"""

@MainActor
final class PrayViewModelTests: XCTestCase {
    // MARK: - Load

    func testLoad_WhenServerReturnsTheFeed_ShouldKeepTheReadablePartsNewestFirst() async {
        // Arrange
        let viewModel = makeViewModel { _ in .json(feedJSON) }

        // Act
        await viewModel.load()

        // Assert
        let feed = viewModel.state.value
        XCTAssertEqual(feed?.today?.tag, "For the Behia trip")
        XCTAssertEqual(feed?.requests.map(\.id), ["r2", "r1"])
        XCTAssertEqual(feed?.nation?.name, "Tausug")
        XCTAssertNil(feed?.nation?.photoURL, "a photo without a licence is not shown")
    }

    func testLoad_WhenThereIsNothingToPrayFor_ShouldBeEmpty() async {
        // Arrange
        let viewModel = makeViewModel { _ in .json(#"{"requests": []}"#) }

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.isEmpty, true)
    }

    func testLoad_WhenOffline_ShouldBeOffline() async {
        // Arrange
        let viewModel = makeViewModel { _ in throw NetworkError.noConnection }

        // Act
        await viewModel.load()

        // Assert
        guard case .offline = viewModel.state else {
            return XCTFail("expected offline, got \(viewModel.state)")
        }
    }

    // MARK: - I prayed

    func testPray_WhenTappedTwice_ShouldCountOneMoreAndSendOnce() async {
        // Arrange
        let posts = Recorder<String>()
        let viewModel = makeViewModel { endpoint in
            if endpoint.method == .post {
                posts.add(endpoint.path)
                return .json("{}")
            }
            return .json(feedJSON)
        }
        await viewModel.load()

        // Act
        await viewModel.pray("r2")
        await viewModel.pray("r2")

        // Assert
        XCTAssertEqual(posts.values, ["prayers/r2/prayed"])
        XCTAssertTrue(viewModel.hasPrayed("r2"))
        XCTAssertEqual(viewModel.state.value?.requests.first?.prayer.prayedCount, 32)
    }

    func testPray_ForTheNation_ShouldCountOnTheNationCard() async {
        // Arrange
        let viewModel = makeViewModel { endpoint in
            .json(endpoint.method == .post ? "{}" : feedJSON)
        }
        await viewModel.load()

        // Act
        await viewModel.pray("n1")

        // Assert
        XCTAssertEqual(viewModel.state.value?.nation?.prayer.prayedCount, 13)
    }

    func testPray_WhenTheServerFails_ShouldTakeItBackAndShowAToast() async {
        // Arrange
        let viewModel = makeViewModel { endpoint in
            endpoint.method == .post ? .json("{}", status: 500) : .json(feedJSON)
        }
        await viewModel.load()

        // Act
        await viewModel.pray("t1")

        // Assert
        XCTAssertFalse(viewModel.hasPrayed("t1"))
        XCTAssertEqual(viewModel.state.value?.today?.prayer.prayedCount, 48)
        XCTAssertNotNil(viewModel.toast)
    }

    func testPray_WhenOffline_ShouldNotSendOrCount() async {
        // Arrange
        let posts = Counter()
        let viewModel = makeViewModel { endpoint in
            if endpoint.method == .post {
                _ = posts.next()
            }
            return .json(feedJSON)
        }
        await viewModel.load()
        viewModel.isOnline = false

        // Act
        await viewModel.pray("t1")

        // Assert
        XCTAssertFalse(viewModel.hasPrayed("t1"))
        XCTAssertNotNil(viewModel.toast)
        XCTAssertEqual(posts.next(), 1)
    }

    func testLoad_WhenTheServerSaysTheyPrayedToday_ShouldShowPrayedAndNotSendAgain() async {
        // Arrange: the app restarted after this person prayed for r2.
        let posts = Counter()
        let prayed = feedJSON.replacingOccurrences(
            of: #""requests": ["#,
            with: #""prayedToday": ["r2"], "requests": ["#
        )
        let viewModel = makeViewModel { endpoint in
            if endpoint.method == .post {
                _ = posts.next()
            }
            return .json(prayed)
        }
        await viewModel.load()

        // Act
        await viewModel.pray("r2")

        // Assert
        XCTAssertTrue(viewModel.hasPrayed("r2"))
        XCTAssertEqual(viewModel.state.value?.requests.first?.prayer.prayedCount, 31)
        XCTAssertEqual(posts.next(), 1)
    }

    func testPlaceLine_WhenThePopulationIsMissing_ShouldShowOnlyTheCountry() {
        // Arrange
        let nation = NationToPray(
            prayer: HomePrayer(id: "n", body: "", prayedCount: 0),
            name: "Tausug",
            country: "Philippines",
            population: 0,
            percentEvangelical: 0
        )

        // Act
        let line = nation.placeLine

        // Assert
        XCTAssertEqual(line, "Philippines")
    }

    // MARK: - Refresh and retries

    func testLoad_WhenARefreshLandsWhilePraying_ShouldKeepTheNewCount() async {
        // Arrange: the server's feed doesn't have this prayer yet.
        let release = Gate()
        let viewModel = makeViewModel { endpoint in
            if endpoint.method == .post {
                await release.wait()
                return .json("{}")
            }
            return .json(feedJSON)
        }
        await viewModel.load()
        let praying = Task { await viewModel.pray("r2") }
        await Task.yield()

        // Act
        await viewModel.load(forceReload: true)
        await release.open()
        await praying.value

        // Assert
        XCTAssertTrue(viewModel.hasPrayed("r2"))
        XCTAssertEqual(viewModel.state.value?.requests.first?.prayer.prayedCount, 32)
    }

    func testPray_WhenItFailsAfterARefresh_ShouldGoBackToTheServerCount() async {
        // Arrange
        let release = Gate()
        let viewModel = makeViewModel { endpoint in
            if endpoint.method == .post {
                await release.wait()
                return .json("{}", status: 500)
            }
            return .json(feedJSON)
        }
        await viewModel.load()
        let praying = Task { await viewModel.pray("r2") }
        await Task.yield()

        // Act
        await viewModel.load(forceReload: true)
        await release.open()
        await praying.value

        // Assert
        XCTAssertFalse(viewModel.hasPrayed("r2"))
        XCTAssertEqual(viewModel.state.value?.requests.first?.prayer.prayedCount, 31)
    }

    func testLoad_WhenTheServerNoLongerListsAPrayer_ShouldClearIt() async {
        // Arrange: yesterday's feed said r2; today's doesn't.
        let calls = Counter()
        let yesterday = feedJSON.replacingOccurrences(
            of: #""requests": ["#,
            with: #""prayedToday": ["r2"], "requests": ["#
        )
        let viewModel = makeViewModel { _ in
            .json(calls.next() == 1 ? yesterday : feedJSON)
        }
        await viewModel.load()

        // Act
        await viewModel.load(forceReload: true)

        // Assert
        XCTAssertFalse(viewModel.hasPrayed("r2"))
    }

    func testPray_WhenTheReplyTimesOut_ShouldTrustTheServerAfterReloading() async {
        // Arrange: the prayer was saved, but its reply was lost.
        let saved = feedJSON
            .replacingOccurrences(
                of: #""requests": ["#,
                with: #""prayedToday": ["r2"], "requests": ["#
            )
            .replacingOccurrences(of: #""prayedCount": 31"#, with: #""prayedCount": 32"#)
        let posted = Counter()
        let viewModel = makeViewModel { endpoint in
            if endpoint.method == .post {
                _ = posted.next()
                throw NetworkError.timeout
            }
            return .json(posted.next() > 1 ? saved : feedJSON)
        }
        await viewModel.load()

        // Act
        await viewModel.pray("r2")

        // Assert
        XCTAssertTrue(viewModel.hasPrayed("r2"))
        XCTAssertEqual(viewModel.state.value?.requests.first?.prayer.prayedCount, 32)
        XCTAssertNil(viewModel.toast)
    }

    // MARK: - What the feed lets through

    func testLoad_ForEachPhotoHost_ShouldShowOnlyJoshuaProjectPhotos() async {
        // Arrange
        let cases: [(url: String, kept: Bool)] = [
            ("https://joshuaproject.net/assets/p1.jpg", true),
            ("https://media.joshuaproject.net/p1.jpg", true),
            ("https://tracker.example.com/p1.jpg", false),
            ("https://joshuaproject.net.example.com/p1.jpg", false),
        ]

        for item in cases {
            let json = feedJSON
                .replacingOccurrences(of: "https://example.com/tausug.jpg", with: item.url)
                .replacingOccurrences(
                    of: #""photoLicensed": false"#,
                    with: #""photoLicensed": true"#
                )
            let viewModel = makeViewModel { _ in .json(json) }

            // Act
            await viewModel.load()

            // Assert
            XCTAssertEqual(viewModel.state.value?.nation?.photoURL != nil, item.kept, item.url)
        }
    }

    func testLoad_WhenOnePartIsMalformed_ShouldKeepTheRest() async {
        // Arrange: today's count is text and one request's count is too.
        let broken = feedJSON
            .replacingOccurrences(of: #""prayedCount": 48"#, with: #""prayedCount": "many""#)
            .replacingOccurrences(of: #""prayedCount": 3,"#, with: #""prayedCount": "few","#)
        let viewModel = makeViewModel { _ in .json(broken) }

        // Act
        await viewModel.load()

        // Assert
        let feed = viewModel.state.value
        XCTAssertNil(feed?.today)
        XCTAssertEqual(feed?.requests.map(\.id), ["r2"])
        XCTAssertEqual(feed?.nation?.name, "Tausug")
    }

    // MARK: - Nation details

    func testLoad_WhenTheNationHasDetails_ShouldKeepTheReadableOnes() async {
        // Arrange
        let withDetails = feedJSON.replacingOccurrences(
            of: #""prayedCount": 12}"#,
            with: #"""
            "prayedCount": 12, "summary": "They live on the islands.", "religion": "Islam",
            "language": "Tausug", "bibleStatus": "New Testament",
            "prayerPoints": ["For workers to go.", "", "For open hearts."]}
            """#
        )
        let viewModel = makeViewModel { _ in .json(withDetails) }

        // Act
        await viewModel.load()

        // Assert
        let nation = viewModel.state.value?.nation
        XCTAssertEqual(nation?.summary, "They live on the islands.")
        XCTAssertEqual(nation?.facts.map(\.label), ["Main religion", "Language", "Bible"])
        XCTAssertEqual(nation?.prayerPoints, ["For workers to go.", "For open hearts."])
    }

    func testLoad_WhenTheNationHasNoDetails_ShouldHaveNoFacts() async {
        // Arrange
        let viewModel = makeViewModel { _ in .json(feedJSON) }

        // Act
        await viewModel.load()

        // Assert
        XCTAssertEqual(viewModel.state.value?.nation?.facts.isEmpty, true)
        XCTAssertEqual(viewModel.state.value?.nation?.prayerPoints, [])
    }

    // MARK: - Nation card

    func testNationLines_ForEachShare_ShouldSayHowManyFollowJesus() {
        // Arrange
        let cases: [(percent: Double, expected: String)] = [
            (0.1, "Very few follow Jesus."),
            (4, "About 4 in 100 follow Jesus."),
            (12.6, "About 13 in 100 follow Jesus."),
        ]

        for item in cases {
            let nation = NationToPray(
                prayer: HomePrayer(id: "n", body: "", prayedCount: 0),
                name: "Tausug",
                country: "Philippines",
                population: 1_300_000,
                percentEvangelical: item.percent
            )

            // Act
            let line = nation.followersLine

            // Assert
            XCTAssertEqual(line, item.expected, "\(item.percent)")
            XCTAssertEqual(nation.placeLine, "Philippines · 1.3 million people")
        }
    }

    // MARK: - Helpers

    private func makeViewModel(
        _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
    ) -> PrayViewModel {
        PrayViewModel(api: PrayerAPI(client: StubHTTPClient(handler)))
    }
}

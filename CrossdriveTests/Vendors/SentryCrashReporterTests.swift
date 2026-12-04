@testable import Crossdrive
import DataLayer
import Sentry
import XCTest

final class SentryCrashReporterTests: XCTestCase {
    func testDSN_WhenTheBuildSetsNone_ShouldBeNil() {
        // Arrange
        let infos: [[String: Any]] = [[:], ["SentryDSN": ""], ["SentryDSN": "  "]]

        // Act
        let results = infos.map { SentryCrashReporter.dsn(in: $0) }

        // Assert
        XCTAssertEqual(results, [nil, nil, nil])
    }

    func testDSN_WhenItIsNotHTTPS_ShouldBeNil() {
        // Arrange
        let info = ["SentryDSN": "http://key@example.invalid/1"]

        // Act
        let result = SentryCrashReporter.dsn(in: info)

        // Assert
        XCTAssertNil(result)
    }

    func testDSN_WhenItIsHTTPS_ShouldBeReturned() {
        // Arrange
        let info = ["SentryDSN": " https://key@example.invalid/1 "]

        // Act
        let result = SentryCrashReporter.dsn(in: info)

        // Assert
        XCTAssertEqual(result, "https://key@example.invalid/1")
    }

    func testConfigure_WhenStarting_ShouldCollectNothingPersonal() {
        // Arrange
        let options = Options()

        // Act
        SentryCrashReporter.configure(options, dsn: "https://key@example.invalid/1")

        // Assert
        XCTAssertEqual(
            [
                options.sendDefaultPii,
                options.attachScreenshot,
                options.attachViewHierarchy,
                options.enableSwizzling,
                options.enableAutoBreadcrumbTracking,
                options.enableAutoSessionTracking,
                options.enableCaptureFailedRequests,
                options.enableAutoPerformanceTracing,
            ],
            Array(repeating: false, count: 8)
        )
    }

    func testScrub_WhenAnEventCarriesWords_ShouldDropThem() {
        // Arrange
        let event = Sentry.Event(level: .error)
        event.message = SentryMessage(formatted: "someone@example.invalid")
        event.breadcrumbs = [Breadcrumb(level: .info, category: "tap")]
        event.extra = ["note": "private"]
        event.exceptions = [Exception(value: "private words", type: "NetworkError 500")]

        // Act
        let scrubbed = SentryCrashReporter.scrub(event)

        // Assert
        XCTAssertNil(scrubbed.message)
        XCTAssertNil(scrubbed.breadcrumbs)
        XCTAssertNil(scrubbed.extra)
        XCTAssertEqual(scrubbed.exceptions?.map(\.value), [nil])
        XCTAssertEqual(scrubbed.exceptions?.map(\.type), ["NetworkError 500"])
    }

    func testReportable_WhenTheErrorCarriesServerWords_ShouldKeepOnlyItsSummary() {
        // Arrange
        let error = NSError(domain: "x", code: 1, userInfo: [NSLocalizedDescriptionKey: "private"])

        // Act
        let reportable = SentryCrashReporter.reportable(error)

        // Assert
        XCTAssertEqual(reportable.domain, "NSError")
        XCTAssertTrue(reportable.userInfo.isEmpty)
    }
}

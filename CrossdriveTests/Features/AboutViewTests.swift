@testable import Crossdrive
import XCTest

final class AboutViewTests: XCTestCase {
    func testVersionLine_WhenTheBundleHasNoVersion_ShouldStillNameTheApp() {
        // Arrange
        let versions: [String?] = ["0.1.0", nil]

        // Act
        let lines = versions.map { AboutView.versionLine($0) }

        // Assert
        XCTAssertEqual(lines, ["CrossDrive 0.1.0", "CrossDrive"])
    }
}

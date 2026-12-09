@testable import Crossdrive
import XCTest

final class MemberProfileTests: XCTestCase {
    func testErrors_WhenOnlyTheNameIsFilled_ShouldHaveNone() {
        // Arrange
        let profile = MemberProfile(
            name: "Joy", mobile: "", email: "", emergencyName: "", emergencyMobile: ""
        )

        // Act
        let errors = profile.errors

        // Assert
        XCTAssertTrue(errors.isEmpty)
    }

    func testErrors_WhenTheNameIsBlank_ShouldAskForIt() {
        // Arrange
        let profile = MemberProfile(
            name: "  ", mobile: "", email: "", emergencyName: "", emergencyMobile: ""
        )

        // Act
        let errors = profile.errors

        // Assert
        XCTAssertEqual(errors[.name], "Enter your name.")
    }

    func testErrors_WhenTheEmergencyContactIsHalfFilled_ShouldAskForTheMissingHalf() {
        // Arrange
        let profile = MemberProfile(
            name: "Joy", mobile: "", email: "", emergencyName: "Liza", emergencyMobile: ""
        )

        // Act
        let errors = profile.errors

        // Assert
        XCTAssertEqual(errors[.emergencyMobile], "Enter a mobile number.")
        XCTAssertNil(errors[.emergencyName])
    }
}

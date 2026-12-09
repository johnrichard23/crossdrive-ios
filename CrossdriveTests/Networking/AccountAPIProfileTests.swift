@testable import Crossdrive
import DataLayer
import XCTest

final class AccountAPIProfileTests: XCTestCase {
    func testProfile_WhenStubAnswers_ShouldMapTheEmergencyContact() async throws {
        // Arrange
        let api = AccountAPI(client: StubHTTPClient(SampleStub.handle))

        // Act
        let profile = try await api.profile()

        // Assert
        XCTAssertEqual(profile.name, "Sample User")
        XCTAssertEqual(profile.emergencyName, "Liza Bañares")
        XCTAssertEqual(profile.emergencyMobile, "09175550198")
    }

    func testUpdateProfile_WhenCalled_ShouldPatchMeWithNormalizedMobilesAndNoEmail() async throws {
        // Arrange
        let client = StubHTTPClient { _ in .json("{}") }
        let profile = MemberProfile(
            name: " Joy ",
            mobile: "+63 917 555 0142",
            email: "joy@example.com",
            emergencyName: "",
            emergencyMobile: ""
        )

        // Act
        try await AccountAPI(client: client).updateProfile(profile)

        // Assert
        let request = try XCTUnwrap(client.requests.first)
        XCTAssertEqual(request.method, .patch)
        XCTAssertEqual(request.path, "me")
        let body = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(request.body)) as? [String: Any]
        )
        XCTAssertEqual(body["name"] as? String, "Joy")
        XCTAssertEqual(body["mobile"] as? String, "09175550142")
        XCTAssertNil(body["email"])
    }
}

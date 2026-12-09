@testable import Crossdrive
import DataLayer
import XCTest

@MainActor
final class PrivacyDataViewModelTests: XCTestCase {
    func testDeleteAccount_WhenTheServerAccepts_ShouldFinishWithoutAnError() async {
        // Arrange
        let model = PrivacyDataViewModel(deleteAccount: {})

        // Act
        await model.deleteAccount()

        // Assert
        XCTAssertFalse(model.deleteFailed)
        XCTAssertFalse(model.isDeleting)
    }

    func testDeleteAccount_WhenItFails_ShouldShowTheErrorAndKeepTheAccount() async {
        // Arrange
        let model = PrivacyDataViewModel(deleteAccount: { throw NetworkError.noConnection })

        // Act
        await model.deleteAccount()

        // Assert
        XCTAssertTrue(model.deleteFailed)
        XCTAssertFalse(model.isDeleting)
    }

    func testDeleteAccount_WhenTheSessionHadEnded_ShouldNotShowADeleteError() async {
        // Arrange: a rejected refresh token signs the user out by itself.
        let model =
            PrivacyDataViewModel(deleteAccount: { throw NetworkError.unauthorized(message: nil) })

        // Act
        await model.deleteAccount()

        // Assert
        XCTAssertFalse(model.deleteFailed)
        XCTAssertFalse(model.isDeleting)
    }

    func testDeleteAccount_WhenTappedTwiceQuickly_ShouldAskTheServerOnce() async {
        // Arrange
        var calls = 0
        let model = PrivacyDataViewModel(deleteAccount: {
            calls += 1
            await Task.yield()
        })

        // Act
        async let first: Void = model.deleteAccount()
        async let second: Void = model.deleteAccount()
        _ = await (first, second)

        // Assert
        XCTAssertEqual(calls, 1)
    }

    func testDeleteAccount_WhenRetriedAfterAFailure_ShouldClearTheError() async {
        // Arrange
        var fail = true
        let model = PrivacyDataViewModel(deleteAccount: {
            if fail {
                fail = false
                throw NetworkError.noConnection
            }
        })
        await model.deleteAccount()

        // Act
        await model.deleteAccount()

        // Assert
        XCTAssertFalse(model.deleteFailed)
    }

    func testDataRequestURL_WhenTheAddressIsValid_ShouldBuildAMailtoWithASubject() throws {
        // Act
        let url = try XCTUnwrap(PrivacyDataViewModel.dataRequestURL(to: "team@example.com"))

        // Assert
        XCTAssertEqual(url.absoluteString, "mailto:team@example.com?subject=Data%20request")
    }

    func testDataRequestURL_WhenThereIsNoAddress_ShouldReturnNil() {
        // Act & Assert
        XCTAssertNil(PrivacyDataViewModel.dataRequestURL(to: nil))
        XCTAssertNil(PrivacyDataViewModel.dataRequestURL(to: "not an address"))
    }
}

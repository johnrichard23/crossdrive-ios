@testable import Crossdrive
import XCTest

final class ContactLegalViewTests: XCTestCase {
    private let terms = URL(string: "https://example.org/terms")
    private let privacy = URL(string: "https://example.org/privacy")

    func testMailto_WhenTheAddressIsValid_ShouldBuildAMailtoURL() {
        // Arrange
        let address = "team@example.org"

        // Act
        let url = ContactLegalView.mailto(address)

        // Assert
        XCTAssertEqual(url?.absoluteString, "mailto:team@example.org")
    }

    func testMailto_WhenTheAddressHasASpaceOrNoAtSign_ShouldReturnNil() {
        // Arrange
        let addresses = ["team member@example.org", "team.example.org", ""]

        // Act
        let urls = addresses.map { ContactLegalView.mailto($0) }

        // Assert
        XCTAssertEqual(urls.compactMap(\.self).count, 0)
    }

    func testLegalLinks_WhenBothAreSet_ShouldListTermsThenPrivacyPolicy() {
        // Arrange
        let links = ContactLegalView.legalLinks(terms: terms, privacy: privacy)

        // Act
        let titles = links.map(\.title)

        // Assert
        XCTAssertEqual(titles, ["Terms", "Privacy policy"])
    }

    func testLegalLinks_WhenPrivacyIsNotSet_ShouldShowOnlyTerms() {
        // Arrange
        let privacy: URL? = nil

        // Act
        let links = ContactLegalView.legalLinks(terms: terms, privacy: privacy)

        // Assert
        XCTAssertEqual(links.map(\.title), ["Terms"])
    }
}

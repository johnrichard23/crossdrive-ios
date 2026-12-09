@testable import Crossdrive
import XCTest

final class OnboardingPageTests: XCTestCase {
    func testCanvasPages_ShouldBeTheThreeFromTheBoardsInOrder() {
        // Act
        let pages = OnboardingPage.canvas

        // Assert: copy is verbatim from boards S01, S01b and S01c.
        XCTAssertEqual(
            pages
                .map { "\(String(localized: $0.title.top)) \(String(localized: $0.title.bottom))" },
            [
                "Bringing the gospel",
                "Where the need is deepest",
                "One trip at a time.",
            ]
        )
        XCTAssertEqual(pages.map { String(localized: $0.message) }, [
            "Bringing the powerful message of the Gospel, about a holy God who saves sinners "
                + "by grace through faith on the person and finished work of Jesus Christ.",
            "To the less reached, to the most vulnerable and to the places where Christ has "
                + "not been named yet.",
            "Through mission trips, mission camps, mission conferences, bible studies, "
                + "school fund for kids, mission and skill-building workshops",
        ])
    }

    func testCanvasPages_ShouldMakeTheBottomLineLoudOnThePhotosAndTheTopOnTheTruck() {
        // Act
        let loudIsTop = OnboardingPage.canvas.map(\.title.loudIsTop)

        // Assert
        XCTAssertEqual(loudIsTop, [false, false, true])
    }

    func testCanvasPages_ShouldUseTwoPhotosThenTheTruck() {
        // Act
        let heroes = OnboardingPage.canvas.map(\.hero)

        // Assert
        guard case .photo = heroes[0], case .photo = heroes[1], case .truck = heroes[2] else {
            return XCTFail("Expected photo, photo, truck; got \(heroes)")
        }
    }

    func testCanvasPages_ShouldHaveUniqueIds() {
        // Act
        let ids = OnboardingPage.canvas.map(\.id)

        // Assert
        XCTAssertEqual(Set(ids).count, ids.count)
    }

    func testCanvasPhotos_ShouldBeInTheAssetCatalog() {
        // Act / Assert
        for case let .photo(asset, _, _) in OnboardingPage.canvas.map(\.hero) {
            XCTAssertNotNil(UIImage(named: asset), "Missing image \(asset)")
        }
        XCTAssertNotNil(UIImage(named: OnboardingPage.truckAsset))
        XCTAssertNotNil(UIImage(named: OnboardingPage.markAsset))
    }
}

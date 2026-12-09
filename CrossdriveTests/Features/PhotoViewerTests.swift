@testable import Crossdrive
import XCTest

final class PhotoViewerTests: XCTestCase {
    private func photo(caption: String?) -> StoryMedia {
        StoryMedia(id: "p", kind: .photo, url: URL(filePath: "/p"), caption: caption)
    }

    func testCaption_WhenThePhotoHasOne_ShouldUseIt() {
        // Arrange
        let media = photo(caption: "Kids' camp, Saturday morning")

        // Act
        let caption = PhotoViewer.caption(for: media, storyTitle: "Kwento ng Behia")

        // Assert
        XCTAssertEqual(caption, "Kids' camp, Saturday morning")
    }

    func testCaption_WhenThePhotoHasNone_ShouldUseTheStoryTitle() {
        // Arrange
        let media = photo(caption: " ")

        // Act
        let caption = PhotoViewer.caption(for: media, storyTitle: "Kwento ng Behia")

        // Assert
        XCTAssertEqual(caption, "Kwento ng Behia")
    }

    func testCounter_WhenOnTheThirdOfFive_ShouldCountFromOne() {
        // Arrange
        let index = 2

        // Act
        let counter = PhotoViewer.counter(index: index, total: 5)

        // Assert
        XCTAssertEqual(counter, "3 of 5")
    }

    func testCaptionLineLimit_WhenTextIsAccessibilitySize_ShouldCapItSoThePhotoStaysVisible() {
        // Arrange
        let sizes = [false, true]

        // Act
        let limits = sizes.map { PhotoViewer.captionLineLimit(isAccessibilitySize: $0) }

        // Assert
        XCTAssertEqual(limits, [nil, 3])
    }

    func testShowsStrip_WhenThereIsOnePhoto_ShouldHideIt() {
        // Arrange
        let counts = [1, 2]

        // Act
        let shown = counts.map { PhotoViewer.showsStrip(photoCount: $0) }

        // Assert
        XCTAssertEqual(shown, [false, true])
    }
}

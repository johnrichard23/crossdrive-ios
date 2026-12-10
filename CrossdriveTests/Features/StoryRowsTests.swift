@testable import Crossdrive
import XCTest

final class StoryRowsTests: XCTestCase {
    private func story(paragraphs: [String] = [], media: [StoryMedia.Kind]) -> Story {
        Story(
            id: "s",
            title: "Title",
            summary: "Made by the youth of Behia.",
            publishedAt: .distantPast,
            paragraphs: paragraphs,
            media: media.enumerated().map { index, kind in
                StoryMedia(id: "\(index)", kind: kind, url: URL(filePath: "/\(index)"))
            }
        )
    }

    func testRowDetail_WhenAFilmOnly_ShouldLeadWithVideo() {
        // Arrange
        let film = story(media: [.video])

        // Act
        let detail = film.rowDetail()

        // Assert
        XCTAssertEqual(detail, "Video · Made by the youth of Behia.")
    }

    func testRowDetail_WhenAPhotoSet_ShouldLeadWithTheCount() {
        // Arrange
        let photos = story(media: [.photo, .photo, .photo])

        // Act
        let detail = photos.rowDetail()

        // Assert
        XCTAssertEqual(detail, "3 photos · Made by the youth of Behia.")
        XCTAssertEqual(photos.markLabel, "3 photos")
    }

    func testMarkLabel_WhenOnePhoto_ShouldBeNil() {
        // Arrange
        let single = story(media: [.photo])

        // Act
        let label = single.markLabel

        // Assert
        XCTAssertNil(label)
        XCTAssertEqual(single.rowDetail(), "Made by the youth of Behia.")
    }

    func testVisible_WhenCollapsed_ShouldKeepOnlyTheFirstParagraph() {
        // Arrange
        let paragraphs = ["One", "Two", "Three"]

        // Act
        let shown = StoryBody.visible(paragraphs, expanded: false)

        // Assert
        XCTAssertEqual(shown, ["One"])
        XCTAssertEqual(StoryBody.visible(paragraphs, expanded: true), paragraphs)
    }

    func testRowDetail_WhenThereIsNoSummary_ShouldDropTheSeparator() {
        // Arrange
        var photos = story(media: [.photo, .photo])
        photos.summary = ""
        var film = story(media: [.video])
        film.summary = ""

        // Act
        let details = [photos.rowDetail(), film.rowDetail()]

        // Assert
        XCTAssertEqual(details, ["2 photos", "Video"])
    }

    func testAsSentence_WhenTheTextHasNoFullStop_ShouldAddOne() {
        // Arrange
        let texts = ["Made by the youth of Behia", "Done.", "Really?", ""]

        // Act
        let sentences = texts.map(\.asSentence)

        // Assert
        XCTAssertEqual(sentences, ["Made by the youth of Behia.", "Done.", "Really?", ""])
    }

    func testUsesGrid_WhenFewerThanFourPhotos_ShouldShowOnePicture() {
        // Arrange
        let counts = [2, 3, 4, 7]

        // Act
        let grids = counts.map { StoryRow.usesGrid(photoCount: $0) }

        // Assert
        XCTAssertEqual(grids, [false, false, true, true])
    }

    func testTiles_WhenManyPhotos_ShouldShowFiveAndTheRestAsACount() {
        // Arrange
        let counts = [1, 6, 7, 12]

        // Act
        let tiles = counts.map { StoryPhotoGrid.tiles(photoCount: $0) }

        // Assert
        XCTAssertEqual(tiles.map(\.photos), [1, 6, 5, 5])
        XCTAssertEqual(tiles.map(\.more), [0, 0, 2, 7])
    }

    func testShows_WhenFewerThanTwoPhotos_ShouldHideTheSection() {
        // Arrange
        let counts = [0, 1, 2]

        // Act
        let shown = counts.map { StoryPhotoGrid.shows(photoCount: $0) }

        // Assert
        XCTAssertEqual(shown, [false, false, true])
    }
}

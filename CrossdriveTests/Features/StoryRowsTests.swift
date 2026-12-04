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

    func testRowDetail_WhenAFilmOpensInSafari_ShouldSaySo() {
        // Arrange
        let film = story(media: [.video])

        // Act
        let detail = film.rowDetail(isOnline: true)

        // Assert
        XCTAssertEqual(detail, "Video · Made by the youth of Behia. Opens in Safari.")
    }

    func testRowDetail_WhenAFilmIsOffline_ShouldSayItNeedsAConnection() {
        // Arrange
        let film = story(media: [.video])

        // Act
        let detail = film.rowDetail(isOnline: false)

        // Assert
        XCTAssertEqual(detail, "Video · Needs a connection.")
        XCTAssertTrue(film.isDimmed(isOnline: false))
    }

    func testRowDetail_WhenAStoryWithAFilmHasAPage_ShouldNotMentionSafari() {
        // Arrange
        let withPage = story(paragraphs: ["Text"], media: [.photo, .video])

        // Act
        let detail = withPage.rowDetail(isOnline: false)

        // Assert
        XCTAssertEqual(detail, "Video · Made by the youth of Behia.")
        XCTAssertFalse(withPage.isDimmed(isOnline: false))
    }

    func testRowDetail_WhenAPhotoSet_ShouldLeadWithTheCount() {
        // Arrange
        let photos = story(media: [.photo, .photo, .photo])

        // Act
        let detail = photos.rowDetail(isOnline: true)

        // Assert
        XCTAssertEqual(detail, "3 photos · Made by the youth of Behia.")
        XCTAssertEqual(photos.markLabel, "· 3 photos")
    }

    func testMarkLabel_WhenOnePhoto_ShouldBeNil() {
        // Arrange
        let single = story(media: [.photo])

        // Act
        let label = single.markLabel

        // Assert
        XCTAssertNil(label)
        XCTAssertEqual(single.rowDetail(isOnline: true), "Made by the youth of Behia.")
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
        let details = [photos.rowDetail(isOnline: true), film.rowDetail(isOnline: true)]

        // Assert
        XCTAssertEqual(details, ["2 photos", "Video · Opens in Safari."])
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
}

@testable import Crossdrive
import XCTest

final class StoryMapperTests: XCTestCase {
    private let mapper = StoryMapper()

    private func dto(
        paragraphs: [String] = ["We left before sunrise."],
        photos: Int = 0,
        film: String? = nil,
        consent: Bool = true
    ) -> StoryDTO {
        var media = (0 ..< photos).map { index in
            StoryDTO.MediaDTO(
                id: "p\(index)", kind: "photo", url: "https://example.com/\(index).jpg",
                hasConsent: consent
            )
        }
        if let film {
            media.append(.init(id: "f", kind: "video", url: film, hasConsent: consent))
        }
        return StoryDTO(
            id: "s1", kind: "trip", title: "Kwento ng Behia",
            publishedAt: "2026-11-20T08:00:00Z", paragraphs: paragraphs, media: media
        )
    }

    func testMark_WhenVideoAndSeveralPhotos_ShouldBeVideo() throws {
        // Act
        let story = try XCTUnwrap(mapper.model(from: dto(photos: 4, film: "https://youtu.be/x")))

        // Assert
        XCTAssertEqual(story.mark, .video)
    }

    func testMark_WhenFourPhotos_ShouldCountThem() throws {
        // Act
        let story = try XCTUnwrap(mapper.model(from: dto(photos: 4)))

        // Assert
        XCTAssertEqual(story.mark, .photos(4))
    }

    func testMark_WhenOnePhoto_ShouldBeNone() throws {
        // Act
        let story = try XCTUnwrap(mapper.model(from: dto(photos: 1)))

        // Assert
        XCTAssertEqual(story.mark, .none)
    }

    func testModel_WhenSomeMediaHasNoConsent_ShouldDropItAndNotCountIt() throws {
        // Arrange
        var dto = dto(photos: 4)
        dto.media?[0].hasConsent = false
        dto.media?[1].hasConsent = nil

        // Act
        let story = try XCTUnwrap(mapper.model(from: dto))

        // Assert
        XCTAssertEqual(story.mark, .photos(2))
    }

    func testModel_WhenNoMediaHasConsent_ShouldHaveNoPictureOrMark() throws {
        // Act
        let story = try XCTUnwrap(mapper.model(from: dto(photos: 4, consent: false)))

        // Assert
        XCTAssertNil(story.coverURL)
        XCTAssertEqual(story.mark, .none)
    }

    func testModel_WhenFilmIsNotHTTPS_ShouldDropIt() throws {
        // Act
        let story = try XCTUnwrap(mapper.model(from: dto(film: "http://youtu.be/x")))

        // Assert
        XCTAssertNil(story.film)
    }

    func testModel_WhenNoIDOrTitle_ShouldBeSkipped() {
        // Arrange
        var noID = dto()
        noID.id = nil
        var noTitle = dto()
        noTitle.title = ""

        // Act
        let stories = mapper.models(from: [noID, noTitle, dto()])

        // Assert
        XCTAssertEqual(stories.map(\.id), ["s1"])
    }

    func testOpening_WhenFilmAndNoText_ShouldOpenTheFilm() throws {
        // Act
        let story = try XCTUnwrap(mapper.model(from: dto(
            paragraphs: [],
            film: "https://youtu.be/x"
        )))

        // Assert
        XCTAssertEqual(story.opening, try .film(XCTUnwrap(URL(string: "https://youtu.be/x"))))
    }

    func testOpening_WhenPhotosAndNoText_ShouldOpenThePhotos() throws {
        // Act
        let story = try XCTUnwrap(mapper.model(from: dto(paragraphs: [], photos: 4)))

        // Assert
        XCTAssertEqual(story.opening, .photos)
    }
}

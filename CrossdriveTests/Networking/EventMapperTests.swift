@testable import Crossdrive
import XCTest

final class EventMapperTests: XCTestCase {
    private let mapper = EventMapper()

    func testDetail_WhenPersonIsGuest_ShouldDropTheMeetup() throws {
        // Arrange
        let dto =
            try decode(#"{"event": \#(event), "meetup": {"point": "Port", "time": "5:30 AM"}}"#)

        // Act
        let detail = try XCTUnwrap(mapper.detail(from: dto))

        // Assert
        XCTAssertNil(detail.meetup)
        XCTAssertNil(detail.registration)
    }

    func testDetail_WhenPersonIsGoing_ShouldKeepTheMeetup() throws {
        // Arrange
        let json = #"""
        {"event": \#(event), "me": {"status": "going", "paid": false},
         "meetup": {"point": "Magallanes port", "time": "5:30 AM"}}
        """#

        // Act
        let detail = try XCTUnwrap(mapper.detail(from: decode(json)))

        // Assert
        XCTAssertEqual(detail.meetup, EventMeetup(point: "Magallanes port", time: "5:30 AM"))
        XCTAssertEqual(detail.bar, .going(paid: false))
    }

    func testDetail_WhenPartsAreUnreadable_ShouldDropThemAndKeepTheRest() throws {
        // Arrange
        let json = #"""
        {"event": \#(event),
         "covers": [{"id": "a", "name": "Boat"}, {"name": "No id"}, {"id": "c", "name": ""}],
         "location": {"name": "Island", "latitude": 99, "longitude": 10},
         "me": {"status": "unknown"},
         "bringList": ["Bible", ""]}
        """#

        // Act
        let detail = try XCTUnwrap(mapper.detail(from: decode(json)))

        // Assert
        XCTAssertEqual(detail.covers.map(\.name), ["Boat"])
        XCTAssertNil(detail.location)
        XCTAssertNil(detail.registration)
        XCTAssertEqual(detail.bringList, ["Bible"])
    }

    func testDetail_WhenPersonIsPending_ShouldDropTheMeetup() throws {
        // Arrange
        let json = #"""
        {"event": \#(event), "me": {"status": "pending"},
         "meetup": {"point": "Magallanes port", "time": "5:30 AM"}}
        """#

        // Act
        let detail = try XCTUnwrap(mapper.detail(from: decode(json)))

        // Assert
        XCTAssertEqual(detail.registration?.status, .pending)
        XCTAssertEqual(detail.bar, .pending)
        XCTAssertNil(detail.meetup)
    }

    func testDetail_WhenPersonIsCancelled_ShouldKeepTheNoteAndDropTheMeetup() throws {
        // Arrange
        let json = #"""
        {"event": \#(event), "me": {"status": "cancelled", "cancelNote": "Boat permit refused."},
         "meetup": {"point": "Magallanes port", "time": "5:30 AM"}}
        """#

        // Act
        let detail = try XCTUnwrap(mapper.detail(from: decode(json)))

        // Assert
        XCTAssertEqual(detail.bar, .cancelled(note: "Boat permit refused."))
        XCTAssertNil(detail.meetup)
    }

    @MainActor
    func testDetail_WhenCancelledWithANote_ShouldKeepTheNoteForTheBody() throws {
        // Arrange
        let json = #"""
        {"event": \#(event), "me": {"status": "cancelled", "cancelNote": "Boat permit refused."}}
        """#

        // Act
        let detail = try XCTUnwrap(mapper.detail(from: decode(json)))

        // Assert
        XCTAssertEqual(detail.bar, .cancelled(note: "Boat permit refused."))
    }

    func testModel_WhenStatusIsFull_ShouldMarkItFullAndClosed() throws {
        // Arrange
        let dto = try JSONDecoder().decode(
            EventDTO.self,
            from: Data(
                #"{"id": "e", "title": "T", "startsAt": "2026-12-11T22:00:00Z", "status": "full"}"#
                    .utf8
            )
        )

        // Act
        let model = try XCTUnwrap(mapper.model(from: dto))

        // Assert
        XCTAssertTrue(model.isFull)
        XCTAssertTrue(model.isClosed)
    }

    func testModel_WhenItHasAPayByDate_ShouldKeepIt() throws {
        // Arrange
        let dto = try JSONDecoder().decode(
            EventDTO.self,
            from: Data(
                #"{"id": "e", "title": "T", "startsAt": "2026-12-11T22:00:00Z", "payBy": "2026-12-01T15:59:00Z"}"#
                    .utf8
            )
        )

        // Act
        let model = try XCTUnwrap(mapper.model(from: dto))

        // Assert
        XCTAssertEqual(model.payBy, try Date("2026-12-01T15:59:00Z", strategy: .iso8601))
    }

    private let event = #"{"id": "e", "title": "T", "startsAt": "2026-12-11T22:00:00Z"}"#

    func testDetail_WhenItHasTeamSlotsAndPay_ShouldKeepThemAndDropAnInsecureQR() throws {
        // Arrange
        let json = #"""
        {"event": \#(event),
         "roles": [{"id": "film", "name": "Film crew", "slotsLeft": 2},
                   {"id": "logistics", "name": "Logistics", "slotsLeft": -1}],
         "pay": {"qrUrl": "http://example.com/qr.png", "gcash": "0917 000 0000"}}
        """#

        // Act
        let detail = try XCTUnwrap(mapper.detail(from: decode(json)))

        // Assert
        XCTAssertEqual(detail.roles.map(\.slotsLabel), ["2 slots left", "Full"])
        XCTAssertNil(detail.pay?.qrURL, "a QR code over plain HTTP could be swapped on the way")
        XCTAssertEqual(detail.pay?.gcashNumber, "0917 000 0000")
    }

    func testDetail_WhenAPhotoIsNotHTTPS_ShouldDropIt() throws {
        // Arrange
        let json = #"""
        {"event": {"id": "e", "title": "T", "startsAt": "2026-12-11T22:00:00Z",
                   "heroImageURL": "http://example.com/hero.jpg"},
         "photos": ["http://example.com/a.jpg", "file:///b.jpg", "https://example.com/c.jpg"]}
        """#

        // Act
        let detail = try XCTUnwrap(mapper.detail(from: decode(json)))

        // Assert
        XCTAssertNil(detail.event.heroImageURL)
        XCTAssertEqual(detail.photoURLs.map(\.lastPathComponent), ["c.jpg"])
    }

    private func decode(_ json: String) throws -> EventDetailDTO {
        try JSONDecoder().decode(EventDetailDTO.self, from: Data(json.utf8))
    }
}

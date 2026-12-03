@testable import Crossdrive
import SwiftUI
import XCTest

final class SplashTests: XCTestCase {
    func testIsShowing_WhenDrawnButStillLaunching_ShouldStay() {
        // Act
        let showing = SplashView.isShowing(drawn: true, flow: .launching)

        // Assert
        XCTAssertTrue(showing)
    }

    func testIsShowing_WhenFlowReadyBeforeTheMarkIsDrawn_ShouldStay() {
        // Act
        let showing = SplashView.isShowing(drawn: false, flow: .main)

        // Assert
        XCTAssertTrue(showing)
    }

    func testIsShowing_WhenDrawnAndFlowReady_ShouldLeave() {
        // Act
        let showing = SplashView.isShowing(drawn: true, flow: .onboarding)

        // Assert
        XCTAssertFalse(showing)
    }

    func testLines_WhenPlaced_ShouldGiveEachLaneAndRingQuarterItsOwnLine() {
        // Arrange
        let rect = CGRect(origin: .zero, size: MarkPath.artSize)

        // Act: one line per stroke, so all four draw at the same time.
        let lanes = MarkPath.lines(.lanes, in: rect)
        let arcs = MarkPath.lines(.arcs, in: rect)

        // Assert
        XCTAssertEqual(lanes.count, 4)
        XCTAssertEqual(arcs.count, 4)
    }

    func testLines_WhenPlaced_ShouldReachTheEdgesOfTheMark() {
        // Arrange
        let rect = CGRect(x: 10, y: 20, width: 116, height: 120)

        // Act
        let bounds = MarkPath.lines(.lanes, in: rect)
            .map(\.boundingBoxOfPath)
            .reduce(CGRect.null) { $0.union($1) }

        // Assert: the lanes run from edge to edge of the placed mark.
        XCTAssertEqual(bounds.minX, rect.minX, accuracy: 0.01)
        XCTAssertEqual(bounds.maxX, rect.maxX, accuracy: 0.01)
        XCTAssertEqual(bounds.minY, rect.minY, accuracy: 0.01)
        XCTAssertEqual(bounds.maxY, rect.maxY, accuracy: 0.01)
    }
}

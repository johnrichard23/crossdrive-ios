@testable import Crossdrive
import UIKit
import XCTest

@MainActor
final class SplashLogoTests: XCTestCase {
    func testLayout_WhenOnScreen_ShouldDrawEveryStroke() {
        // Arrange
        let view = SplashLogoUIView(drawsAtOnce: false)

        // Act
        show(view)

        // Assert
        XCTAssertEqual(strokes(of: view).count, 8)
        // Each stroke grows from nothing to the whole line.
        let draws = strokes(of: view)
            .compactMap { $0.animation(forKey: "draw") as? CABasicAnimation }
        XCTAssertEqual(draws.count, 8)
        XCTAssertTrue(draws.allSatisfy { $0.keyPath == "strokeEnd" })
        XCTAssertTrue(draws.allSatisfy { $0.fromValue as? NSNumber == 0 })
        XCTAssertTrue(draws.allSatisfy { $0.toValue as? NSNumber == 1 })
    }

    func testLayout_WhenReduceMotion_ShouldShowTheMarkWithoutDrawing() {
        // Arrange
        let view = SplashLogoUIView(drawsAtOnce: true)

        // Act
        show(view)

        // Assert: full strokes, nothing animating them.
        XCTAssertEqual(strokes(of: view).count, 8)
        XCTAssertTrue(strokes(of: view)
            .allSatisfy { $0.animationKeys() == nil && $0.strokeEnd == 1 })
    }

    private func show(_ view: SplashLogoUIView) {
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        view.frame = CGRect(x: 0, y: 0, width: 208, height: 208 * SplashLogoUIView.aspect)
        window.addSubview(view)
        view.layoutIfNeeded()
    }

    private func strokes(of view: SplashLogoUIView) -> [CAShapeLayer] {
        view.subviews.first?.layer.mask?.sublayers?.compactMap { $0 as? CAShapeLayer } ?? []
    }
}

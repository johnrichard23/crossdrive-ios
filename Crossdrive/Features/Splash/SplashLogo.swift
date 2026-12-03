import DesignSystem
import SwiftUI
import UIKit

/// The splash logo with its mark drawing itself. UIKit is used here because
/// a Core Animation stroke runs outside the app, so it keeps moving while the
/// first screen is built underneath; a SwiftUI shape animation stalls then.
struct SplashLogo: UIViewRepresentable {
    /// Reduce Motion: show the whole logo at once.
    let drawsAtOnce: Bool

    func makeUIView(context _: Context) -> SplashLogoUIView {
        SplashLogoUIView(drawsAtOnce: drawsAtOnce)
    }

    func updateUIView(_: SplashLogoUIView, context _: Context) {}
}

/// The light-text logo, masked so its name always shows and its mark shows
/// only as far as the lane and ring strokes have drawn.
final class SplashLogoUIView: UIView {
    /// The logo artwork is 900 × 238. The mark fills its first 231 points and
    /// the name starts at 271; the name's reveal starts inside that gap.
    private static let art = CGSize(width: 900, height: 238)
    private static let markArtWidth: CGFloat = 231
    private static let nameArtStart: CGFloat = 250

    /// Height over width, for sizing the view.
    static let aspect = art.height / art.width

    private let drawsAtOnce: Bool
    private let logo = UIImageView(image: UIImage(named: "Logo/Lockup"))
    private let reveal = CALayer()
    private let name = CALayer()
    private let strokes: [(part: MarkPath.Part, layer: CAShapeLayer)] = MarkPath.Part.allCases
        .flatMap { part in part.lines.map { _ in (part, CAShapeLayer()) } }
    private var started = false

    init(drawsAtOnce: Bool) {
        self.drawsAtOnce = drawsAtOnce
        super.init(frame: .zero)
        // The light-text logo on pine, in both light and dark mode.
        overrideUserInterfaceStyle = .dark
        logo.contentMode = .scaleAspectFit
        addSubview(logo)
        name.backgroundColor = UIColor.black.cgColor
        reveal.addSublayer(name)
        for stroke in strokes {
            stroke.layer.fillColor = nil
            stroke.layer.strokeColor = UIColor.black.cgColor
            reveal.addSublayer(stroke.layer)
        }
        logo.layer.mask = reveal
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not used")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        logo.frame = bounds
        reveal.frame = bounds
        let nameX = bounds.width * Self.nameArtStart / Self.art.width
        name.frame = CGRect(x: nameX, y: 0, width: bounds.width - nameX, height: bounds.height)
        let mark = CGRect(
            x: 0,
            y: 0,
            width: bounds.width * Self.markArtWidth / Self.art.width,
            height: bounds.height
        )
        for part in MarkPath.Part.allCases {
            let layers = strokes.filter { $0.part == part }.map(\.layer)
            for (layer, line) in zip(layers, MarkPath.lines(part, in: mark)) {
                layer.path = line
                layer.lineWidth = part.artWidth * mark.width / MarkPath.artSize.width
            }
        }
        CATransaction.commit()
        startIfNeeded()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }

    /// Adds the draw-on once the view is on screen and has a size. The strokes'
    /// own value is 1, so once the animations end the whole mark stays.
    private func startIfNeeded() {
        guard !started, window != nil, bounds.width > 0 else { return }
        started = true
        guard !drawsAtOnce else { return }
        typealias Timing = DesignSystem.Motion.Splash
        let now = CACurrentMediaTime()
        for stroke in strokes {
            let draw = CABasicAnimation(keyPath: "strokeEnd")
            draw.fromValue = 0
            draw.toValue = 1
            draw.fillMode = .backwards
            draw.timingFunction = Timing.curve
            let lanes = stroke.part == .lanes
            draw.duration = lanes ? Timing.lanesDuration : Timing.arcsDuration
            draw.beginTime = now + (lanes ? Timing.lanesDelay : Timing.arcsDelay)
            stroke.layer.add(draw, forKey: "draw")
        }
    }
}

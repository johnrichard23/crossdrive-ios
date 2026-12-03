import DesignSystem
import SwiftUI

/// The first screen after the launch screen: the CrossDrive Missions logo on
/// pine. Its name shows from the start while its mark draws itself, lanes
/// first, then the ring. It calls `onFinish` once the mark has held, and the
/// root fades it out when the app is also ready.
struct SplashView: View {
    var onFinish: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The logo's width on screen; its height follows the artwork.
    private static let logoWidth: CGFloat = 208

    var body: some View {
        SplashLogo(drawsAtOnce: reduceMotion)
            .frame(width: Self.logoWidth, height: Self.logoWidth * SplashLogoUIView.aspect)
            .accessibilityElement()
            .accessibilityLabel(Text("CrossDrive Missions"))
            .accessibilityAddTraits(.isImage)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(CDColor.launchPine)
            .ignoresSafeArea()
            .task { await play() }
    }

    /// The splash stays until the mark is drawn and the app knows where to go.
    static func isShowing(drawn: Bool, flow: AppFlow) -> Bool {
        !drawn || flow == .launching
    }

    private func play() async {
        typealias Timing = DesignSystem.Motion.Splash
        try? await Task.sleep(for: .seconds(reduceMotion ? Timing.reducedHold : Timing.total))
        guard !Task.isCancelled else { return }
        onFinish()
    }
}

/// The centrelines of the mark's lanes and ring, in the artwork's 580 × 600
/// space. Stroked wide enough to cover the artwork, they reveal the mark as
/// they grow.
enum MarkPath {
    enum Part: CaseIterable {
        case lanes, arcs

        /// The stroke that covers this part, in artwork points.
        var artWidth: CGFloat {
            self == .lanes ? 56 : 70
        }

        var lines: [Path] {
            self == .lanes ? MarkPath.lanes : MarkPath.arcs
        }
    }

    static let artSize = CGSize(width: 580, height: 600)

    /// Each line of `part`, placed on a mark drawn in `rect`.
    static func lines(_ part: Part, in rect: CGRect) -> [CGPath] {
        let scale = rect.width / artSize.width
        let place = CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: scale, y: scale)
        return part.lines.map { $0.applying(place).cgPath }
    }

    /// Four lanes, each coming in from the top or bottom edge and turning out
    /// to the side, mirrored about the centre.
    static let lanes: [Path] = [
        (261, 272, -1, -1),
        (317, 272, 1, -1),
        (261, 330, -1, 1),
        (317, 330, 1, 1),
    ].map { laneX, laneY, side, end in
        Path { path in
            let edgeY = end < 0 ? 0 : artSize.height
            let edgeX = side < 0 ? 0 : artSize.width
            path.move(to: CGPoint(x: laneX, y: edgeY))
            path.addLine(to: CGPoint(x: laneX, y: laneY + 77 * end))
            path.addCurve(
                to: CGPoint(x: laneX + 80 * side, y: laneY),
                control1: CGPoint(x: laneX, y: laneY + 35 * end),
                control2: CGPoint(x: laneX + 35 * side, y: laneY)
            )
            path.addLine(to: CGPoint(x: edgeX, y: laneY))
        }
    }

    /// The ring's four quarters, each starting at the top or bottom and
    /// sweeping out to the side, like the lanes.
    static let arcs: [Path] = [(-90.0, -180.0), (-90, 0), (90, 180), (90, 0)].map { start, finish in
        Path { path in
            let centre = CGPoint(x: 290, y: 300)
            let steps = 24
            for step in 0 ... steps {
                let degrees = start + (finish - start) * Double(step) / Double(steps)
                let radians = degrees * .pi / 180
                let point = CGPoint(
                    x: centre.x + 232 * cos(radians),
                    y: centre.y + 232 * sin(radians)
                )
                if step == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }
}

#Preview {
    SplashView()
}

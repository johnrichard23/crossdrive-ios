import DesignSystem
import QuartzCore

extension DesignSystem.Motion {
    /// The splash: the mark's four lanes draw in from the edges, the ring
    /// follows, then a short hold before the app fades in. 1.2 s in all.
    enum Splash {
        /// The lanes start after a beat on plain pine, matching the launch screen.
        static let lanesDelay: TimeInterval = 0.15
        static let lanesDuration: TimeInterval = 0.5
        /// The ring starts before the lanes finish, so it reads as one stroke.
        static let arcsDelay: TimeInterval = 0.55
        static let arcsDuration: TimeInterval = 0.4
        /// From the first frame until the splash may leave.
        static let total: TimeInterval = 1.2
        /// Under Reduce Motion the whole mark shows at once for this long.
        static let reducedHold: TimeInterval = 0.5

        /// The app's ease-out (0.23, 1, 0.32, 1), for Core Animation.
        static var curve: CAMediaTimingFunction {
            CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
        }
    }
}

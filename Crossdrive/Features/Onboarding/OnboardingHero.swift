import DesignSystem
import SwiftUI

/// The picture at the top of a page, laid out as on the 390-wide canvas boards.
struct OnboardingHero: View {
    let hero: OnboardingPage.Hero
    let visible: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var animation: Animation? {
        reduceMotion ? nil : DesignSystem.Motion.enter
    }

    var body: some View {
        switch hero {
        case let .photo(asset, label, focus):
            photo(asset, label: label, focus: focus)
        case .truck:
            truck
        }
    }

    // MARK: - Photo

    /// A 600 × 460 crop starting 60 left of the screen, melting into Pine at the
    /// top (so the logo reads) and at the bottom (so the title does).
    private func photo(
        _ asset: String,
        label: LocalizedStringResource,
        focus: UnitPoint
    ) -> some View {
        Color.clear
            .frame(height: 460)
            .overlay(alignment: .topLeading) {
                CoverPhoto(asset: asset, size: CGSize(width: 600, height: 460), focus: focus)
                    .offset(x: -60)
                    .accessibilityLabel(Text(label))
                    .accessibilityAddTraits(.isImage)
            }
            .overlay(alignment: .top) {
                // Darker than the board's 120pt fade through the logo's height, so the white
                // lockup (and its small "MISSIONS" line) stays readable over a bright sky.
                LinearGradient(
                    stops: [
                        .init(color: CDColor.launchPine, location: 0),
                        .init(color: CDColor.launchPine.opacity(0.75), location: 0.55),
                        .init(color: CDColor.launchPine.opacity(0), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 170)
            }
            .overlay(alignment: .bottom) {
                LinearGradient(
                    stops: [
                        .init(color: CDColor.launchPine.opacity(0), location: 0),
                        .init(color: CDColor.launchPine, location: 0.92),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 250)
            }
            .clipped()
            .opacity(visible ? 1 : 0)
            .animation(animation, value: visible)
    }

    // MARK: - Truck

    /// The purple mark behind, the pickup driving in over a soft ground shadow.
    private var truck: some View {
        // Sized by the frame, not by the oversized pictures, so the page keeps the screen's width.
        Color.clear.frame(height: 460).overlay(alignment: .topLeading) { truckArt }
            .clipped()
    }

    private var truckArt: some View {
        ZStack(alignment: .topLeading) {
            Image(OnboardingPage.markAsset)
                .resizable()
                .scaledToFit()
                .frame(width: 410)
                .shadow(color: .black.opacity(0.7), radius: 9, x: 10, y: 16)
                .offset(x: 130, y: 22)
                .opacity(visible ? 1 : 0)
                .offset(y: visible || reduceMotion ? 0 : 8)
                .scaleEffect(visible || reduceMotion ? 1 : 0.97)
                .accessibilityHidden(true)

            Circle()
                .fill(RadialGradient(
                    colors: [.black.opacity(0.6), .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: 185
                ))
                .frame(width: 370, height: 370)
                .scaleEffect(y: 24 / 370)
                .frame(width: 370, height: 24)
                .offset(x: 20, y: 418)
                .accessibilityHidden(true)

            Image(OnboardingPage.truckAsset)
                .resizable()
                .scaledToFit()
                .frame(width: 466)
                .offset(x: -82, y: 263)
                .offset(x: visible || reduceMotion ? 0 : -36)
                .opacity(visible ? 1 : 0)
                .animation(animation?.delay(OnboardingTiming.truckAfterMark), value: visible)
                .accessibilityLabel(Text("The CrossDrive pickup truck driving"))
                .accessibilityAddTraits(.isImage)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .animation(animation, value: visible)
    }
}

/// A photo cropped to fill `size`, keeping the `focus` part in view: the same
/// as CSS `background-size: cover` with a background position.
private struct CoverPhoto: View {
    let asset: String
    let size: CGSize
    let focus: UnitPoint

    var body: some View {
        if let image = UIImage(named: asset) {
            let scale = max(size.width / image.size.width, size.height / image.size.height)
            let shown = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            Image(uiImage: image)
                .resizable()
                .frame(width: shown.width, height: shown.height)
                .offset(
                    x: -(shown.width - size.width) * focus.x,
                    y: -(shown.height - size.height) * focus.y
                )
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .clipped()
        }
    }
}

#Preview("Photo") {
    OnboardingHero(hero: OnboardingPage.canvas[0].hero, visible: true)
        .background(CDColor.launchPine)
        .theme(.crossdrive)
}

#Preview("Truck") {
    OnboardingHero(hero: .truck, visible: true)
        .background(CDColor.launchPine)
        .theme(.crossdrive)
}

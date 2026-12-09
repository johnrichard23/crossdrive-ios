import DesignSystem
import SwiftUI

/// One page: the picture, then the title and text under it. The title and text
/// rise in as the page arrives; under Reduce Motion they are simply there.
struct OnboardingPageView: View {
    let page: OnboardingPage
    let isCurrent: Bool
    /// The first page waits for its photo to fade in; later pages start as they slide in.
    let isFirst: Bool
    /// Room kept under the text for the step count and the button; grows with them.
    let controlsRoom: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var arrived = false

    /// Where the title starts, measured from the top of the screen on the board.
    private static let textTop: CGFloat = 452

    private var textDelay: Double {
        isFirst ? OnboardingTiming.textAfterPhoto : OnboardingTiming.textAfterSlide
    }

    private var visible: Bool {
        arrived || reduceMotion
    }

    /// The two title sizes, in points at the default text size (boards S01 to S01c). The big
    /// ones are the quiet words; at accessibility text sizes they drop to the loud size, so the
    /// longest word still fits the width (design-system §17).
    private static let loudSize: CGFloat = 30
    private static let quietSize: CGFloat = 40

    /// One line: the quiet words big, semibold and accent purple, the loud words in the bold
    /// face and white (design-system §17). It wraps only when the text size forces it to.
    /// Built from plain strings, so no String Catalog key is looked up for the joined line.
    private var title: some View {
        let top = run(page.title.top, loud: page.title.loudIsTop)
        let bottom = run(page.title.bottom, loud: !page.title.loudIsTop)
        return Text(top + AttributedString(" ") + bottom)
            .lineSpacing(4)
            .accessibilityAddTraits(.isHeader)
    }

    private func run(_ words: LocalizedStringResource, loud: Bool) -> AttributedString {
        var text = AttributedString(String(localized: words))
        let size = loud || typeSize.isAccessibilitySize ? Self.loudSize : Self.quietSize
        let face = loud
            ? theme.typeface.display?.bold ?? "Outfit-Bold"
            : theme.typeface.display?.semibold ?? "Outfit-SemiBold"
        text.font = .custom(face, size: size, relativeTo: .title)
        text.foregroundColor = loud ? CDColor.onPine : CDColor.accentOnPine
        return text
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            OnboardingHero(hero: page.hero, visible: visible)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    title
                        .rise(visible, delay: textDelay)
                    Text(page.message)
                        .textRole(.callout)
                        .foregroundStyle(CDColor.onPineMuted)
                        .rise(visible, delay: textDelay + OnboardingTiming.messageAfterTitle)
                }
                .padding(.horizontal, 24)
                .padding(.top, Self.textTop)
                .padding(.bottom, controlsRoom)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        // The pager adds the status-bar inset; the board's measurements start at the screen top.
        .ignoresSafeArea(.container, edges: .top)
        // Animates in once, the first time the page arrives. Never hidden again, so a page
        // sliding away keeps its picture and text, and going back doesn't replay it.
        .onChange(of: isCurrent, initial: true) { _, current in
            if current {
                arrived = true
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private extension View {
    /// Fades in while moving up a little, after `delay`.
    func rise(_ visible: Bool, delay: Double) -> some View {
        modifier(Rise(visible: visible, delay: delay))
    }
}

private struct Rise: ViewModifier {
    let visible: Bool
    let delay: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(visible ? 1 : 0)
            .offset(y: visible || reduceMotion ? 0 : 10)
            .animation(reduceMotion ? nil : DesignSystem.Motion.enter.delay(delay), value: visible)
    }
}

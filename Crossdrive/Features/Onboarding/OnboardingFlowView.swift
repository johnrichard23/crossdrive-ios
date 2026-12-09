import DesignSystem
import SwiftUI

/// Swipeable pages on Pine, with the logo and Skip on top, and a step count,
/// bars and one primary button at the bottom (canvas S01, S01b, S01c).
struct OnboardingFlowView: View {
    @State private var viewModel: OnboardingViewModel

    /// The controls' height and the home indicator's, measured so the text always clears them.
    @State private var controlsHeight: CGFloat = 0
    @State private var bottomInset: CGFloat = 0

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Board margins: 24 each side, with Skip's own padding making up the right.
    private static let margin: CGFloat = 24
    /// The board's room under the text; larger text can ask for more.
    private static let minimumControlsRoom: CGFloat = 200
    /// How far above the controls the text fades out when it scrolls under them.
    private static let fadeHeight: CGFloat = 24

    init(viewModel: OnboardingViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ZStack {
            CDColor.launchPine

            TabView(selection: $viewModel.index) {
                ForEach(Array(viewModel.pages.enumerated()), id: \.element.id) { index, page in
                    OnboardingPageView(
                        page: page,
                        isCurrent: index == viewModel.index,
                        isFirst: index == 0,
                        controlsRoom: controlsRoom
                    )
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .ignoresSafeArea()
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: {
            bottomInset = $0
        }
        .overlay(alignment: .top) { header }
        .overlay(alignment: .bottom) { controls }
        // Pine is dark in both modes, so the text and logo always use their dark-mode look.
        .environment(\.colorScheme, .dark)
        .dsHaptic(.selection, trigger: viewModel.index)
        .task { viewModel.start() }
    }

    /// Paging slides sideways; under Reduce Motion the page just changes.
    private func advance() {
        withAnimation(reduceMotion ? nil : DesignSystem.Motion.enter) {
            viewModel.advance()
        }
    }

    private var controlsRoom: CGFloat {
        max(Self.minimumControlsRoom, controlsHeight + bottomInset + theme.spacing.groupGap)
    }

    private var primaryTitle: LocalizedStringKey {
        viewModel.isLastPage ? "Show me the trips" : "Continue"
    }

    // MARK: - Header

    /// Always laid out, so the logo doesn't move when Skip goes on the last page.
    private var header: some View {
        HStack {
            Image("Logo/Lockup")
                .resizable()
                .scaledToFit()
                .frame(height: 34)
                // The logo sits on Pine in both modes, so it is always the white one.
                .environment(\.colorScheme, .dark)
                .accessibilityLabel(Text("CrossDrive Missions"))
            Spacer()
            Button("Skip") { viewModel.finish() }
                .buttonStyle(.plain)
                .textRole(.body)
                .foregroundStyle(CDColor.onPine)
                .frame(minWidth: 44, minHeight: 44)
                .padding(.horizontal, theme.spacing.xs)
                .opacity(viewModel.showsSkip ? 1 : 0)
                .disabled(!viewModel.showsSkip)
                .accessibilityHidden(!viewModel.showsSkip)
        }
        .padding(.leading, Self.margin)
        .padding(.trailing, theme.spacing.screenMarginCompact)
        .animation(reduceMotion ? nil : DesignSystem.Motion.enter, value: viewModel.showsSkip)
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(spacing: theme.spacing.groupGap) {
            OnboardingProgress(step: viewModel.index + 1, of: viewModel.pages.count)
            Button(action: advance) {
                Text(primaryTitle)
            }
            .buttonStyle(.ds(.primary))
            // The dark-mode primary is pale lavender; the board shows the purple one with white
            // text.
            .environment(\.colorScheme, .light)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { controlsHeight = $0 }
        .padding(.horizontal, Self.margin)
        .padding(.bottom, theme.spacing.xs)
        // At large text sizes the message scrolls; it fades into Pine under the controls
        // instead of showing through them.
        .background(alignment: .bottom) {
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [CDColor.launchPine.opacity(0), CDColor.launchPine],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: Self.fadeHeight)
                CDColor.launchPine
            }
            .padding(.top, -Self.fadeHeight)
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
    }
}

#Preview {
    OnboardingFlowView(viewModel: OnboardingViewModel(pages: OnboardingPage.canvas) { _ in })
        .theme(.crossdrive)
}

import DesignSystem
import SwiftUI

/// Shows whichever flow the coordinator says, cross-fading between them, with
/// the login gate and notification sheets over it, and a banner when the
/// device is offline.
struct RootView: View {
    @Bindable var coordinator: AppCoordinator

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var splashDrawn = false
    @State private var splashGone = false

    private var showsSplash: Bool {
        SplashView.isShowing(drawn: splashDrawn, flow: coordinator.flow)
    }

    var body: some View {
        // A VStack, not a top safe-area inset: tab screens with their own
        // header (Home, Events, Ministries) drew under an inset banner.
        VStack(spacing: 0) {
            offlineBanner
            flowContent
        }
        .background(theme.background)
        .accessibilityHidden(showsSplash)
        // Over everything, so the first screen builds and loads underneath it.
        .overlay {
            ZStack {
                if showsSplash {
                    SplashView { splashDrawn = true }
                        .transition(.opacity)
                        // Runs once the fade-out has finished.
                        .onDisappear { splashGone = true }
                }
            }
            .animation(DesignSystem.Motion.exit, value: showsSplash)
        }
        .animation(DesignSystem.Motion.enter, value: coordinator.flow)
        // The banner pushes the screen down: movement, so none under Reduce Motion.
        .animation(reduceMotion ? nil : DesignSystem.Motion.enter, value: coordinator.isOnline)
        .environment(\.accountGate, AccountGate { trip, action in
            coordinator.requireAccount(for: trip, action)
        })
        .environment(\.isOnline, coordinator.isOnline)
        .environment(\.featureFlags, coordinator.container.services.flags)
        // A link opened at a cold start (and the sign-in it may need) waits
        // for the splash to finish leaving.
        .sheet(
            item: splashGone ? $coordinator.loginGate : .constant(nil),
            onDismiss: coordinator.loginGateDidDismiss
        ) { gate in
            EntryView(viewModel: gate.viewModel) { coordinator.loginGate = nil }
        }
        .sheet(item: splashGone ? $coordinator.presentedLink : .constant(nil)) { presented in
            switch presented.link {
            case let .item(id): ItemSheetView(itemID: id, container: coordinator.container)
            case let .trip(id): MyTripSheet(tripID: id, container: coordinator.container)
            }
        }
        .onOpenURL { coordinator.handle(url: $0) }
        .task { await coordinator.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await coordinator.sceneDidBecomeActive() }
            }
        }
    }
}

private extension RootView {
    var flowContent: some View {
        ZStack {
            switch coordinator.flow {
            case .launching:
                Color.clear
            case .onboarding:
                OnboardingFlowView(
                    viewModel: OnboardingViewModel(
                        pages: OnboardingPage.sample,
                        onFinish: coordinator.finishOnboarding
                    )
                )
                .transition(.opacity)
            case .auth:
                SignInView(viewModel: SignInViewModel(signIn: coordinator.signIn))
                    .transition(.opacity)
            case .main:
                MainTabView(coordinator: coordinator)
                    .id(coordinator.mainResetToken)
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder var offlineBanner: some View {
        if coordinator.flow == .main, !coordinator.isOnline {
            DSBanner(
                String(localized: "You're offline. What you see may be out of date."),
                kind: .warning
            )
            .screenMargins()
            .transition(.opacity)
        }
    }
}

#Preview("Launching") {
    RootView(coordinator: AppCoordinator(container: .preview()))
        .theme(.system)
}

@testable import Crossdrive
import XCTest

@MainActor
final class AppCoordinatorTests: XCTestCase {
    private let suiteName = "AppCoordinatorTests"
    private let user = SessionState.signedIn(AppUser(id: "1"))

    override func setUp() {
        super.setUp()
        UserDefaults().removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        UserDefaults().removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testFlow_WhenNotStarted_ShouldBeLaunching() {
        // Act
        let coordinator = makeCoordinator(AppFeatures())

        // Assert
        XCTAssertEqual(coordinator.flow, .launching)
    }

    func testStart_WhenGuestFirstAndOnboardingOff_ShouldShowMain() async {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures(authentication: .optional))

        // Act
        await coordinator.start()

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
    }

    func testStart_WhenSignInRequiredAndNoSession_ShouldShowAuth() async {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures(authentication: .required))

        // Act
        await coordinator.start()

        // Assert
        XCTAssertEqual(coordinator.flow, .auth)
    }

    func testStart_WhenSignInRequiredAndSessionRestores_ShouldShowMain() async {
        // Arrange
        let coordinator = makeCoordinator(
            AppFeatures(authentication: .required),
            session: FakeAuthSession(state: user)
        )

        // Act
        await coordinator.start()

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
    }

    func testStart_WhenOnboardingOn_ShouldShowOnboardingFirst() async {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures(onboarding: true))

        // Act
        await coordinator.start()

        // Assert
        XCTAssertEqual(coordinator.flow, .onboarding)
    }

    func testFinishOnboarding_WhenOnboardingShowing_ShouldShowMainAndRememberIt() async {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures(onboarding: true))
        await coordinator.start()

        // Act
        coordinator.finishOnboarding()

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
        XCTAssertTrue(coordinator.container.onboarding.isDone(for: .signedOut))
    }

    func testFinishOnboarding_WhenShowingTheTrips_ShouldLandOnTheEventsTab() async {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures(onboarding: true))
        await coordinator.start()

        // Act
        coordinator.finishOnboarding(showingTrips: true)

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
        XCTAssertEqual(coordinator.selectedTab, .events)
        XCTAssertTrue(coordinator.container.onboarding.isDone(for: .signedOut))
    }

    func testFinishOnboarding_WhenSkipped_ShouldLandOnHome() async {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures(onboarding: true))
        await coordinator.start()

        // Act
        coordinator.finishOnboarding()

        // Assert
        XCTAssertEqual(coordinator.selectedTab, .home)
    }

    func testFinishOnboarding_WhenSignInRequired_ShouldContinueToAuth() async {
        // Arrange: onboarding before sign-in, nobody signed in yet.
        let features = AppFeatures(
            authentication: .required,
            onboarding: true,
            onboardingPlacement: .beforeSignIn
        )
        let coordinator = makeCoordinator(features)
        await coordinator.start()

        // Act
        coordinator.finishOnboarding()

        // Assert
        XCTAssertEqual(coordinator.flow, .auth)
    }

    func testFinishOnboarding_WhenTripsAndSignInFirst_ShouldLandOnEventsAfterSignIn() async throws {
        // Arrange: onboarding before sign-in; the trips button is tapped, then the person signs in.
        let features = AppFeatures(
            authentication: .required,
            onboarding: true,
            onboardingPlacement: .beforeSignIn
        )
        let coordinator = makeCoordinator(features, session: FakeAuthSession())
        await coordinator.start()
        coordinator.finishOnboarding(showingTrips: true)
        XCTAssertEqual(coordinator.flow, .auth)

        // Act
        try await coordinator.signIn(Credentials(email: "dana@example.com", password: "secret"))

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
        XCTAssertEqual(coordinator.selectedTab, .events)
    }

    func testStart_WhenCalledAgainAfterFinishing_ShouldNotRouteAgain() async {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures(onboarding: true))
        await coordinator.start()
        coordinator.finishOnboarding()

        // Act
        await coordinator.start()

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
    }

    func testOpenEventsTab_WhenOnHome_ShouldPopHomeAndShowTheEventsRoot() {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures())
        coordinator.homePath = [.myTrip("sorsogon")]
        coordinator.eventsPath = [.detail("behia")]

        // Act
        coordinator.openEventsTab()

        // Assert
        XCTAssertEqual(coordinator.homePath, [])
        XCTAssertEqual(coordinator.eventsPath, [])
        XCTAssertEqual(coordinator.selectedTab, .events)
    }

    func testOpenEventsTab_WhenOnAnotherTab_ShouldLeaveHomeAsItWas() {
        // Arrange
        let coordinator = makeCoordinator(AppFeatures())
        coordinator.homePath = [.detail("behia")]
        coordinator.selectedTab = .profile

        // Act
        coordinator.openEventsTab()

        // Assert
        XCTAssertEqual(coordinator.homePath, [.detail("behia")])
        XCTAssertEqual(coordinator.selectedTab, .events)
    }

    private func makeCoordinator(
        _ features: AppFeatures,
        session: any AuthSession = NoAuthSession()
    ) -> AppCoordinator {
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        let container = DependencyContainer.preview(
            features: features,
            session: session,
            onboarding: OnboardingStore(defaults: defaults)
        )
        return AppCoordinator(container: container)
    }
}

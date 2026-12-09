@testable import Crossdrive
import DataLayer
import XCTest

/// Sign-in, sign-out and the login gate. Launch routing is in `AppCoordinatorTests`.
@MainActor
final class AppCoordinatorAccountTests: XCTestCase {
    private let suiteName = "AppCoordinatorAccountTests"
    private let dana = AppUser(id: "u1", name: "Dana")
    private let credentials = Credentials(email: "dana@example.com", password: "secret")

    override func setUp() {
        super.setUp()
        UserDefaults().removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        UserDefaults().removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: - Login gate

    func testRequireAccount_WhenGuestInAnOptionalApp_ShouldOpenTheGateAndHoldTheAction() async {
        // Arrange
        let coordinator = await startedCoordinator(AppFeatures(authentication: .optional))
        let ran = Counter()

        // Act
        coordinator.requireAccount { _ = ran.next() }

        // Assert
        XCTAssertNotNil(coordinator.loginGate)
        XCTAssertEqual(ran.next(), 1, "the action should not have run yet")
    }

    func testRequireAccount_WhenTheGuestSignsIn_ShouldRunTheActionOnceAndCloseTheGate(
    ) async throws {
        // Arrange
        let coordinator = await startedCoordinator(AppFeatures(authentication: .optional))
        let ran = Counter()
        coordinator.requireAccount { _ = ran.next() }

        // Act
        try await coordinator.signIn(credentials)

        // Assert
        XCTAssertNil(coordinator.loginGate)
        XCTAssertEqual(ran.next(), 2, "the action should have run exactly once")
    }

    func testRequireAccount_WhenTheGateIsCancelled_ShouldDropTheAction() async throws {
        // Arrange
        let coordinator = await startedCoordinator(AppFeatures(authentication: .optional))
        let ran = Counter()
        coordinator.requireAccount { _ = ran.next() }
        coordinator.loginGate = nil
        coordinator.loginGateDidDismiss()

        // Act: signing in later does not resurrect the old action.
        try await coordinator.signIn(credentials)

        // Assert
        XCTAssertEqual(ran.next(), 1, "the action should never have run")
    }

    func testRequireAccount_WhenAnotherRequestComesWhileTheGateIsOpen_ShouldKeepTheFirst() async {
        // Arrange
        let coordinator = await startedCoordinator(AppFeatures(authentication: .optional))
        let first = Counter()
        let second = Counter()
        coordinator.requireAccount(for: GateTrip(title: "A", detail: "", imageURL: nil)) {
            _ = first.next()
        }
        let gate = coordinator.loginGate?.id

        // Act
        coordinator.requireAccount(for: GateTrip(title: "B", detail: "", imageURL: nil)) {
            _ = second.next()
        }

        // Assert
        XCTAssertEqual(coordinator.loginGate?.id, gate)
        XCTAssertEqual(coordinator.loginGate?.viewModel.trip?.title, "A")
        XCTAssertEqual(second.next(), 1, "the second action should never be held or run")
    }

    func testGateSignIn_WhenTheGateWasCancelledWhileSigningIn_ShouldDropTheSession() async {
        // Arrange
        let session = FakeAuthSession(signInResult: .success(dana))
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .optional),
            session: session
        )
        let ran = Counter()
        coordinator.requireAccount { _ = ran.next() }
        let viewModel = coordinator.loginGate?.viewModel
        viewModel?.email = "dana@example.com"
        viewModel?.password = "secret"

        // Act: Cancel is tapped, then the request that was out comes back.
        coordinator.loginGate = nil
        coordinator.loginGateDidDismiss()
        await viewModel?.signInTapped()

        // Assert
        await waitUntil { coordinator.session == .signedOut }
        XCTAssertEqual(coordinator.session, .signedOut)
        XCTAssertEqual(ran.next(), 1, "the action should never have run")
        let signOuts = await session.signOutCalls
        XCTAssertEqual(signOuts, 1)
    }

    func testRequireAccount_WhenAlreadySignedIn_ShouldRunTheActionAtOnce() async {
        // Arrange
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .optional),
            session: FakeAuthSession(state: .signedIn(dana))
        )
        let ran = Counter()

        // Act
        coordinator.requireAccount { _ = ran.next() }

        // Assert
        XCTAssertNil(coordinator.loginGate)
        XCTAssertEqual(ran.next(), 2)
    }

    func testRequireAccount_WhenTheAppHasNoAccounts_ShouldRunTheActionAtOnce() async {
        // Arrange
        let coordinator = await startedCoordinator(AppFeatures(authentication: .none))
        let ran = Counter()

        // Act
        coordinator.requireAccount { _ = ran.next() }

        // Assert
        XCTAssertNil(coordinator.loginGate)
        XCTAssertEqual(ran.next(), 2)
    }

    // MARK: - Sign in

    func testSignIn_WhenSignInIsRequired_ShouldLeaveTheAuthFlowForMain() async throws {
        // Arrange
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .required),
            session: FakeAuthSession(signInResult: .success(dana))
        )
        XCTAssertEqual(coordinator.flow, .auth)

        // Act
        try await coordinator.signIn(credentials)

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
        XCTAssertEqual(coordinator.session, .signedIn(dana))
    }

    func testSignIn_WhenSignInIsRequiredAndOnboardingFollowsIt_ShouldShowOnboarding() async throws {
        // Arrange
        let features = AppFeatures(
            authentication: .required,
            onboarding: true,
            onboardingPlacement: .afterSignIn
        )
        let coordinator = await startedCoordinator(features)

        // Act
        try await coordinator.signIn(credentials)

        // Assert
        XCTAssertEqual(coordinator.flow, .onboarding)
    }

    func testSignIn_WhenTheServerRejectsIt_ShouldThrowAndStaySignedOut() async {
        // Arrange
        let session = FakeAuthSession(signInResult: .failure(AuthError.invalidCredentials))
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .optional),
            session: session
        )

        // Act and Assert
        do {
            try await coordinator.signIn(credentials)
            XCTFail("signIn should have thrown")
        } catch {
            XCTAssertEqual(error as? AuthError, .invalidCredentials)
        }
        XCTAssertEqual(coordinator.session, .signedOut)
    }

    // MARK: - Sign out

    func testSignOut_WhenAccountsAreOptional_ShouldStayOnMainAsGuestWithFreshTabs() async {
        // Arrange
        let session = FakeAuthSession(state: .signedIn(dana))
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .optional),
            session: session
        )
        let tokenBefore = coordinator.mainResetToken

        // Act
        await coordinator.signOut()

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
        XCTAssertEqual(coordinator.session, .signedOut)
        XCTAssertNotEqual(coordinator.mainResetToken, tokenBefore)
        let calls = await session.signOutCalls
        XCTAssertEqual(calls, 1)
    }

    func testSignOut_WhenSignInIsRequired_ShouldReturnToTheAuthFlow() async {
        // Arrange
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .required),
            session: FakeAuthSession(state: .signedIn(dana))
        )
        XCTAssertEqual(coordinator.flow, .main)

        // Act
        await coordinator.signOut()

        // Assert
        XCTAssertEqual(coordinator.flow, .auth)
    }

    // MARK: - Delete account

    func testDeleteAccount_WhenTheServerAccepts_ShouldSignOutAndStayOnMainAsGuest(
    ) async throws {
        // Arrange
        let session = FakeAuthSession(state: .signedIn(dana))
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .optional),
            session: session
        )

        // Act
        try await coordinator.deleteAccount()

        // Assert
        XCTAssertEqual(coordinator.flow, .main)
        XCTAssertEqual(coordinator.session, .signedOut)
        let deleteCalls = await session.deleteAccountCalls
        let signOutCalls = await session.signOutCalls
        XCTAssertEqual(deleteCalls, 1)
        XCTAssertEqual(signOutCalls, 1)
        XCTAssertTrue(coordinator.showsAccountDeleted)
    }

    func testDeleteAccount_WhenTheServerRefuses_ShouldThrowAndStaySignedIn() async {
        // Arrange
        let session = FakeAuthSession(
            state: .signedIn(dana),
            deleteAccountError: NetworkError.server(status: 500, message: nil)
        )
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .optional),
            session: session
        )

        // Act
        var thrown: (any Error)?
        do {
            try await coordinator.deleteAccount()
        } catch {
            thrown = error
        }

        // Assert
        XCTAssertNotNil(thrown)
        XCTAssertEqual(coordinator.session, .signedIn(dana))
        XCTAssertFalse(coordinator.showsAccountDeleted)
        let signOutCalls = await session.signOutCalls
        XCTAssertEqual(signOutCalls, 0)
    }

    func testSession_WhenItEndsByItself_ShouldReturnToTheAuthFlow() async {
        // Arrange: for example, the server rejected the refresh token.
        let session = FakeAuthSession(state: .signedIn(dana))
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .required),
            session: session
        )
        XCTAssertEqual(coordinator.flow, .main)

        // Act
        await session.send(.signedOut)
        await waitUntil { coordinator.flow == .auth }

        // Assert
        XCTAssertEqual(coordinator.flow, .auth)
        XCTAssertEqual(coordinator.session, .signedOut)
    }

    func testSession_WhenItEndsByItself_ShouldClearTheSavedTrips() async throws {
        // Arrange: Dana's trips are saved on the phone.
        let session = FakeAuthSession(state: .signedIn(dana))
        let coordinator = await startedCoordinator(
            AppFeatures(authentication: .required),
            session: session
        )
        let store = coordinator.container.myTripsStore
        _ = try await coordinator.container.myTrips.all()

        // Act
        await session.send(.signedOut)
        for _ in 0 ..< 1000 where try await !store.all().isEmpty {
            await Task.yield()
        }

        // Assert
        let saved = try await store.all()
        XCTAssertEqual(saved.count, 0)
    }

    // MARK: - Helpers

    private func startedCoordinator(
        _ features: AppFeatures,
        session: (any AuthSession)? = nil
    ) async -> AppCoordinator {
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        let container = DependencyContainer.preview(
            features: features,
            session: session ?? FakeAuthSession(),
            onboarding: OnboardingStore(defaults: defaults)
        )
        let coordinator = AppCoordinator(container: container)
        await coordinator.start()
        return coordinator
    }

    /// Lets other main-actor work run until `condition` holds. No sleeping.
    private func waitUntil(_ condition: @MainActor () -> Bool) async {
        for _ in 0 ..< 1000 {
            if condition() {
                return
            }
            await Task.yield()
        }
    }
}

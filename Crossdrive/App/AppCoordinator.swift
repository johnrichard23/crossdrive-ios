import Foundation
import Observation

/// Owns which flow is on screen, who is signed in, the login gate, where a
/// link or a notification sends the user, and whether the device is online.
/// `RootView` switches on `flow`.
///
/// One-way doors (launch finished, onboarding finished, sign-in finished in a
/// required-account app) change the flow instead of pushing a screen, so
/// there is nothing to go back to.
@Observable @MainActor
final class AppCoordinator {
    /// A request to sign in, shown as a sheet over the current screen.
    struct LoginGate: Identifiable {
        let id: UUID
        /// The sheet's one view model, made when it is asked for and freed with the gate.
        let viewModel: EntryViewModel
    }

    /// Something a notification tap opens, shown as a sheet over the current screen.
    struct PresentedLink: Identifiable {
        let id = UUID()
        let link: DeepLink
    }

    private enum Presentation {
        /// A link: build the whole stack in its tab.
        case navigate
        /// A notification tap: a sheet, so the user keeps their place.
        case sheet
    }

    private struct PendingLink {
        let link: DeepLink
        let presentation: Presentation
    }

    private(set) var flow: AppFlow = .launching
    private(set) var session: SessionState = .signedOut
    /// Changes when the main tabs must be rebuilt from scratch (sign-out), so
    /// nothing of the previous user is left on screen.
    private(set) var mainResetToken = UUID()
    private(set) var isOnline = true
    var loginGate: LoginGate?
    var presentedLink: PresentedLink?
    /// The "Your account is deleted" screen, shown over Home after a delete.
    var showsAccountDeleted = false
    var selectedTab = MainTab.home
    var itemsPath: [SampleRoute] = []
    var homePath: [EventsRoute] = []
    var eventsPath: [EventsRoute] = []
    var ministriesPath: [MinistriesRoute] = []
    var prayPath: [PrayRoute] = []

    let container: DependencyContainer

    private let router: DeepLinkRouter
    private var pendingAction: (@MainActor () -> Void)?
    private var pendingLink: PendingLink?
    /// Set when onboarding asked for the trips; used once the main screen is up.
    private var opensTripsOnMain = false
    private var sessionObservation: Task<Void, Never>?
    private var connectivityObservation: Task<Void, Never>?

    private var services: PlatformServices {
        container.services
    }

    init(container: DependencyContainer, router: DeepLinkRouter = DeepLinkRouter()) {
        self.container = container
        self.router = router
    }

    /// Restores the session, then leaves the splash for the right flow.
    /// Safe to call again: only the first call does anything.
    func start() async {
        guard flow == .launching else { return }
        session = await container.session.restore()
        services.crashReporter.setUserID(session.user?.id)
        observeSession()
        observeConnectivity()
        services.analytics.track(.appOpened)
        runStartupTasks(.launch)
        if session.user != nil {
            runStartupTasks(.signedIn)
        }
        route()
    }

    /// Onboarding is over: remember it and move on. Skip lands on Home; the last
    /// page's button asks for the trips, so it lands on the Events tab, even when
    /// sign-in comes first.
    func finishOnboarding(showingTrips: Bool = false) {
        container.onboarding.markDone(for: session)
        services.analytics.track(.onboardingFinished)
        opensTripsOnMain = showingTrips
        route()
    }

    // MARK: - Links and notifications

    /// A URL opened the app (or arrived while it was open).
    func handle(url: URL) {
        guard let link = router.parse(url) else {
            AppLog.navigation.info("Ignored a link that isn't one of ours")
            return
        }
        services.analytics.track(.deepLinkOpened)
        receive(link, as: .navigate)
    }

    /// The user tapped a notification whose payload carried `link`.
    func handlePushTap(link text: String) {
        guard let link = router.parse(text) else {
            AppLog.navigation.info("Ignored a notification link that isn't one of ours")
            return
        }
        services.analytics.track(.pushTapped)
        receive(link, as: .sheet)
    }

    // MARK: - Accounts

    /// Runs `action` now if the user may do it, or after they sign in.
    ///
    /// In an app with optional accounts, a guest is shown the login gate and
    /// the action runs once they have signed in. Cancelling the gate drops the
    /// action; it is never retried on its own. Anywhere else there is nothing
    /// to ask, so the action runs at once.
    func requireAccount(
        for trip: GateTrip? = nil,
        _ action: @escaping @MainActor () -> Void
    ) {
        guard container.features.authentication == .optional, session == .signedOut else {
            action()
            return
        }
        // One gate at a time: its trip and its action are set together, so a
        // second request while the sheet is open can't leave them out of step.
        guard loginGate == nil else { return }
        pendingAction = action
        let id = UUID()
        loginGate = LoginGate(id: id, viewModel: EntryViewModel(
            trip: trip,
            accountAPI: container.accountAPI,
            imageLoader: container.imageLoader,
            facebook: container.services.facebook,
            signIn: { [weak self] credentials in try await self?.signIn(credentials, from: id) },
            signInWithSocial: { [weak self] credential in
                try await self?.signIn(with: credential, from: id)
            }
        ))
    }

    /// The sheet went away without a sign-in (cancel button or swipe down).
    func loginGateDidDismiss() {
        pendingAction = nil
    }

    /// Whether a guest must sign in before an action that needs an account.
    var needsSignIn: Bool {
        container.features.authentication == .optional && session == .signedOut
    }

    /// The sign-in screen as a step inside another sheet (giving), for a guest
    /// who picked an amount first. `then` runs once the sign-in has worked. If
    /// the person left that step while the request was out, nothing carries on.
    /// The session stays: they did sign in, and signing out here could end a
    /// newer sign-in made in the meantime.
    func signInStep(
        reminder: GateTrip,
        isWanted: @escaping @MainActor () -> Bool,
        then: @escaping @MainActor () async -> Void
    ) -> EntryViewModel {
        EntryViewModel(
            trip: reminder,
            accountAPI: container.accountAPI,
            imageLoader: container.imageLoader,
            facebook: container.services.facebook,
            signIn: { [weak self] credentials in
                guard let self else { return }
                let user = try await container.session.signIn(credentials)
                try await finishStepSignIn(user, isWanted: isWanted, then: then)
            },
            signInWithSocial: { [weak self] credential in
                guard let self else { return }
                let user = try await container.session.signIn(with: credential)
                try await finishStepSignIn(user, isWanted: isWanted, then: then)
            }
        )
    }

    private func finishStepSignIn(
        _ user: AppUser,
        isWanted: @MainActor () -> Bool,
        then: @MainActor () async -> Void
    ) async throws {
        guard isWanted() else {
            throw CancellationError()
        }
        apply(.signedIn(user))
        await then()
    }

    func signIn(_ credentials: Credentials) async throws {
        let user = try await container.session.signIn(credentials)
        apply(.signedIn(user))
    }

    private func signIn(with credential: SocialCredential, from gate: LoginGate.ID) async throws {
        let user = try await container.session.signIn(with: credential)
        try await finishGateSignIn(user, from: gate)
    }

    /// Signs in for one login gate. If the person cancelled that gate while the
    /// request was out, the session it made is dropped and nothing carries on.
    private func signIn(_ credentials: Credentials, from gate: LoginGate.ID) async throws {
        let user = try await container.session.signIn(credentials)
        try await finishGateSignIn(user, from: gate)
    }

    private func finishGateSignIn(_ user: AppUser, from gate: LoginGate.ID) async throws {
        guard loginGate?.id == gate else {
            await signOut()
            throw CancellationError()
        }
        apply(.signedIn(user))
    }

    func signOut() async {
        await container.signOut()
        apply(.signedOut)
    }

    /// Deletes the account on the server, then signs out the usual way, which
    /// clears this phone. Throws, still signed in, if the server refused.
    func deleteAccount() async throws {
        try await container.session.deleteAccount()
        await signOut()
        showsAccountDeleted = true
    }

    /// Edit profile saved a new name: Profile shows it now, and after a relaunch.
    func updateUserName(_ name: String) async {
        guard case var .signedIn(user) = session, user.name != name else { return }
        user.name = name
        session = .signedIn(user)
        await container.session.updateUser(user)
    }

    /// The app came back to the foreground.
    func sceneDidBecomeActive() async {
        await container.refreshSessionIfNeeded()
    }

    // MARK: - Private

    private func observeSession() {
        let updates = container.session.stateUpdates
        sessionObservation = Task { [weak self] in
            for await state in updates {
                self?.apply(state)
            }
        }
    }

    private func observeConnectivity() {
        let updates = services.connectivity.updates
        connectivityObservation = Task { [weak self] in
            for await isOnline in updates {
                self?.isOnline = isOnline
            }
        }
    }

    /// Takes a new session state, from our own sign-in or sign-out or from the
    /// session changing by itself. Safe to apply twice.
    private func apply(_ state: SessionState) {
        guard state != session else { return }
        session = state
        services.crashReporter.setUserID(state.user?.id)

        switch state {
        case .signedIn:
            services.analytics.track(.signedIn)
            let action = pendingAction
            pendingAction = nil
            loginGate = nil
            runStartupTasks(.signedIn)
            route()
            action?()
        case .signedOut:
            services.analytics.track(.signedOut)
            Task { await container.clearSavedData() }
            // Nothing of the last user's place in the app carries over.
            pendingAction = nil
            pendingLink = nil
            opensTripsOnMain = false
            loginGate = nil
            presentedLink = nil
            selectedTab = .home
            itemsPath = []
            homePath = []
            eventsPath = []
            ministriesPath = []
            prayPath = []
            route()
            mainResetToken = UUID()
        }
    }

    private func route() {
        let next = LaunchRouter.flow(
            features: container.features,
            session: session,
            onboardingDone: container.onboarding.isDone(for: session)
        )
        flow = next
        AppLog.navigation.info("Flow: \(String(describing: next), privacy: .public)")
        if next == .main, opensTripsOnMain {
            opensTripsOnMain = false
            openEventsTab()
        }
        openPendingLinkIfPossible()
    }

    private func receive(_ link: DeepLink, as presentation: Presentation) {
        pendingLink = PendingLink(link: link, presentation: presentation)
        openPendingLinkIfPossible()
    }

    /// A link can arrive before there is anywhere to put it (during launch,
    /// onboarding or sign-in). It waits, and opens once the main screen is up.
    /// Opens an event's detail on the Events tab, with the list behind it.
    func openEvent(_ id: Event.ID) {
        selectedTab = .events
        eventsPath = [.detail(id)]
    }

    /// Shows the Events tab at its first screen. Leaving from Home also pops Home,
    /// so the trip that is over or cancelled isn't left open there.
    func openEventsTab() {
        if selectedTab == .home {
            homePath = []
        }
        eventsPath = []
        selectedTab = .events
    }

    /// Opens a joined trip on the Events tab, with the list behind it.
    func openMyTrip(_ id: Event.ID) {
        selectedTab = .events
        eventsPath = [.myTrip(id)]
    }

    private func openPendingLinkIfPossible() {
        guard flow == .main, let pending = pendingLink else { return }
        pendingLink = nil

        // A trip is the user's own, so a guest signs in first; it then opens
        // in place, since a sheet can't appear while the sign-in sheet leaves.
        if case let .trip(id) = pending.link, session == .signedOut {
            requireAccount { [weak self] in self?.openMyTrip(id) }
            return
        }

        switch pending.presentation {
        case .navigate:
            switch pending.link {
            case let .item(id):
                selectedTab = .events
                itemsPath = [.detail(id)]
            case let .trip(id):
                openMyTrip(id)
            }
        case .sheet:
            presentedLink = PresentedLink(link: pending.link)
        }
    }

    private func runStartupTasks(_ trigger: StartupTask.Trigger) {
        let tasks = services.startupTasks.filter { $0.trigger == trigger }
        guard !tasks.isEmpty else { return }
        Task {
            for task in tasks {
                await task.run()
            }
        }
    }
}

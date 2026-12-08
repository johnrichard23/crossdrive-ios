import DesignSystem
import SwiftUI

/// The guest or signed-in home: five peer tabs, each with its own stack. The
/// selected tab and the Events stack live on the coordinator, so a link or a
/// notification can open the right place.
/// Tapping the tab you are already on pops it back to its root.
struct MainTabView: View {
    @Bindable private var coordinator: AppCoordinator
    @State private var models: MainTabModels

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
        let models = MainTabModels(container: coordinator.container)
        models.isSignedIn = { [weak coordinator] in coordinator?.session.user != nil }
        models.openEventsTab = { [weak coordinator] in
            coordinator?.eventsPath = []
            coordinator?.selectedTab = .events
        }
        _models = State(initialValue: models)
    }

    var body: some View {
        TabView(selection: tabSelection) {
            HomeView(
                viewModel: models.home,
                stories: models.stories,
                makeTripScreen: models.tripScreen,
                path: $coordinator.homePath,
                onSeeOtherTrips: { [weak models, weak coordinator] in
                    // Home goes back to its first screen, so the cancelled trip isn't left open
                    // there.
                    coordinator?.homePath = []
                    models?.seeOtherTrips()
                }
            )
            .tabItem { Label(MainTab.home.title, image: MainTab.home.iconName) }
            .tag(MainTab.home)

            EventsView(
                viewModel: models.events,
                myTrips: models.myTrips,
                isSignedIn: coordinator.session.user != nil,
                makeTripScreen: models.tripScreen,
                path: $coordinator.eventsPath
            )
            .tabItem { Label(MainTab.events.title, image: MainTab.events.iconName) }
            .tag(MainTab.events)

            MinistriesView(
                viewModel: models.ministries,
                path: $coordinator.ministriesPath,
                makeDetail: { id in
                    MinistryDetailViewModel(
                        api: coordinator.container.ministriesAPI,
                        ministryID: id,
                        imageLoader: coordinator.container.imageLoader,
                        reporter: coordinator.container.services.crashReporter
                    )
                },
                makeGive: giveViewModel
            )
            .tabItem { Label(MainTab.ministries.title, image: MainTab.ministries.iconName) }
            .tag(MainTab.ministries)

            PrayView(viewModel: models.pray, path: $coordinator.prayPath)
                .tabItem { Label(MainTab.pray.title, image: MainTab.pray.iconName) }
                .tag(MainTab.pray)

            NavigationStack {
                ProfileView(
                    coordinator: coordinator,
                    myTrips: models.myTrips,
                    onSeeAllTrips: {
                        models.events.scope = .mine
                        coordinator.eventsPath = []
                        coordinator.selectedTab = .events
                    }
                )
                .navigationDestination(for: EventsRoute.self) { route in
                    switch route {
                    case .myTrip, .schedule, .activity, .stories, .story: models.tripScreen(route)
                    case let .detail(id):
                        EventDetailView(
                            viewModel: models.events.detailViewModel(for: id),
                            onOpenTrip: { coordinator.openMyTrip(id) },
                            onSeeOtherTrips: { [weak models] in models?.seeOtherTrips() }
                        )
                    }
                }
            }
            .tabItem { Label(MainTab.profile.title, image: MainTab.profile.iconName) }
            .tag(MainTab.profile)
        }
    }

    /// The giving sheet's model. A guest signs in as one of its steps; whether
    /// that is needed is asked again on each Continue.
    private func giveViewModel(for ministry: Ministry) -> GiveViewModel {
        let coordinator = coordinator
        let signIn: GiveViewModel.SignInMaker? =
            coordinator.container.features.authentication == .optional
                ? { reminder, isWanted, then in
                    coordinator.signInStep(reminder: reminder, isWanted: isWanted, then: then)
                }
                : nil
        return GiveViewModel(
            ministry: ministry,
            api: coordinator.container.ministriesAPI,
            reporter: coordinator.container.services.crashReporter,
            userName: { coordinator.session.user?.name },
            needsSignIn: { coordinator.needsSignIn },
            makeSignIn: signIn
        )
    }

    private var tabSelection: Binding<MainTab> {
        Binding(
            get: { coordinator.selectedTab },
            set: { newValue in
                if newValue == coordinator.selectedTab {
                    switch newValue {
                    case .home: coordinator.homePath.removeAll()
                    case .events: coordinator.eventsPath.removeAll()
                    case .ministries: coordinator.ministriesPath.removeAll()
                    case .pray: coordinator.prayPath.removeAll()
                    case .profile: break
                    }
                }
                coordinator.selectedTab = newValue
            }
        )
    }
}

#Preview {
    MainTabView(coordinator: AppCoordinator(container: .preview()))
        .theme(.crossdrive)
}

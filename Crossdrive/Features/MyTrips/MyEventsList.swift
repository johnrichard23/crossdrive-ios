import DataLayer
import DesignSystem
import SwiftUI

/// Events › My events: the trips coming up, then the ones the person went on.
struct MyEventsList: View {
    @Bindable var viewModel: MyTripsViewModel
    let onSeeOpenEvents: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.isOnline) private var isOnline
    @Environment(\.accountGate) private var accountGate

    var body: some View {
        content
            .dsToast($viewModel.toast)
            .onChange(of: isOnline) { _, isOnline in
                if isOnline {
                    Task { await viewModel.connectionRestored() }
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            EventsSkeleton()
        case let .loaded(trips) where trips.isEmpty:
            empty.offlineNote()
        case let .loaded(trips):
            // Moves a trip to Past if it ends while the list is open.
            TimelineView(.everyMinute) { context in
                list(trips)
                    .onChange(of: context.date) { Task { await viewModel.load() } }
            }
            .offlineNote()
        case .failed:
            DSStateView.error(
                message: "Check your connection, then try again.",
                title: "Couldn't load your trips"
            ) {
                Task { await viewModel.load(forceReload: true) }
            }
        case .offline:
            DSStateView.offline { Task { await viewModel.load(forceReload: true) } }
        }
    }

    /// A guest is offered the sign-in that brings their trips back.
    private var empty: some View {
        DSStateView(
            "You haven't joined a trip yet.",
            message: "Register for one and your checklist and meeting point show here.",
            actionTitle: "See open events",
            action: onSeeOpenEvents,
            secondaryActionTitle: viewModel.isGuest ? "Sign in" : nil,
            secondaryAction: viewModel.isGuest ? { accountGate {} } : nil
        )
    }

    private func list(_ trips: MyTripsList) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                // With nothing in the past the list needs no headings.
                if !trips.past.isEmpty, !trips.upcoming.isEmpty {
                    heading("Coming up")
                }
                ForEach(trips.upcoming) { trip in
                    NavigationLink(value: EventsRoute.myTrip(trip.id)) {
                        MyTripCard(trip: trip)
                    }
                    .buttonStyle(.plain)
                }
                if !trips.past.isEmpty {
                    heading("Past trips")
                        .padding(.top, trips.upcoming.isEmpty ? 0 : 8)
                    ForEach(trips.past) { trip in
                        PastTripCard(trip: trip)
                    }
                }
            }
            .screenMargins()
            .padding(.bottom, theme.spacing.groupGap)
        }
        .refreshable { await viewModel.load(forceReload: true) }
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .textRole(.title3, emphasized: true)
            .accessibilityAddTraits(.isHeader)
    }
}

@MainActor
private func myEventsPreview(now: Date) -> some View {
    let container = DependencyContainer.preview(client: StubHTTPClient(SampleStub.handle))
    let viewModel = MyTripsViewModel(
        repository: container.myTrips,
        isSignedIn: { true },
        now: { now }
    )
    return NavigationStack {
        MyEventsList(viewModel: viewModel, onSeeOpenEvents: {})
            .task { await viewModel.load() }
    }
    .theme(.crossdrive)
}

#Preview("Upcoming and past") { myEventsPreview(now: .now) }
// Every stub trip has ended by then, so only the past cards show.
#Preview("Past only") { myEventsPreview(now: .distantFuture) }

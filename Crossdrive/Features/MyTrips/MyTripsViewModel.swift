import DataLayer
import DesignSystem
import Foundation
import Observation

/// Joined trips split the way My events shows them.
struct MyTripsList: Equatable {
    /// Not over yet, soonest first. Includes cancelled ones until their date.
    var upcoming: [MyTrip]
    /// Trips the person went on, newest first.
    var past: [MyTrip]

    /// An ended trip the person never got to go on is dropped.
    static func sorting(_ trips: [MyTrip], now: Date) -> MyTripsList {
        MyTripsList(
            upcoming: trips.filter { !$0.hasEnded(now: now) }
                .sorted { $0.event.startsAt < $1.event.startsAt },
            past: trips.filter { $0.isPast(now: now) }
                .sorted { $0.event.startsAt > $1.event.startsAt }
        )
    }

    /// Every trip, for Profile, which orders them itself.
    var all: [MyTrip] {
        upcoming + past
    }

    var isEmpty: Bool {
        upcoming.isEmpty && past.isEmpty
    }
}

/// The trips the person joined, for Events › My events and Profile.
/// Shaped like `EventsViewModel`; reads through the saved copy, so the list
/// opens offline once it has loaded.
@Observable @MainActor
final class MyTripsViewModel {
    private(set) var state: LoadState<MyTripsList> = .loading
    var toast: DSToast?

    private let repository: Repository<MyTrip>
    private let isSignedIn: @MainActor () -> Bool
    private let now: () -> Date
    private var loadToken = 0

    init(
        repository: Repository<MyTrip>,
        isSignedIn: @escaping @MainActor () -> Bool,
        now: @escaping () -> Date = Date.init
    ) {
        self.repository = repository
        self.isSignedIn = isSignedIn
        self.now = now
    }

    /// A guest has no trips, so nothing is asked of the server.
    var isGuest: Bool {
        !isSignedIn()
    }

    /// Where the person stands on an event, for the Events list; `nil` if not joined.
    func status(of eventID: Event.ID) -> MyTrip.Status? {
        guard let list = state.value else { return nil }
        return (list.upcoming + list.past).first { $0.id == eventID }?.status
    }

    func load(forceReload: Bool = false) async {
        if case let .loaded(list) = state, !forceReload {
            // A trip may have ended since: move it, without asking the server.
            let sorted = MyTripsList.sorting(list.all, now: now())
            if sorted != list {
                state = .loaded(sorted)
            }
            return
        }
        loadToken += 1
        let token = loadToken
        guard isSignedIn() else {
            state = .loaded(MyTripsList(upcoming: [], past: []))
            return
        }
        let hadContent = state.value != nil
        if !hadContent {
            state = .loading
        }

        do {
            let trips = try await repository.all()
            guard token == loadToken else { return }
            state = .loaded(.sorting(trips, now: now()))
        } catch {
            guard token == loadToken, !Self.isCancellation(error) else { return }
            if hadContent {
                toast = .error(error.userMessage)
            } else {
                state = error.isOffline ? .offline : .failed(error.userMessage)
            }
        }
    }

    /// The device is back online: retry what failed because it wasn't.
    func connectionRestored() async {
        switch state {
        case .offline, .failed: await load()
        case .loading, .loaded: break
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? NetworkError) == .cancelled
    }
}

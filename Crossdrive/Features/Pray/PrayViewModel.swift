import DataLayer
import DesignSystem
import Observation

/// The Pray tab: today's item, the people group of the day and the prayer
/// requests, each with "I prayed". Only CrossDrive admins post; nothing here
/// lets a member post.
@Observable @MainActor
final class PrayViewModel {
    private(set) var state: LoadState<PrayFeed> = .loading
    var toast: DSToast?
    /// Set by the screen from the connection; "I prayed" waits for one.
    var isOnline = true

    private let api: PrayerAPI
    private let reporter: any CrashReporter
    private var loadToken = 0
    /// Items this person prayed for on this visit, and ones still sending.
    private var prayed: Set<HomePrayer.ID> = []
    private var sending: Set<HomePrayer.ID> = []

    init(api: PrayerAPI, reporter: any CrashReporter = NoCrashReporter()) {
        self.api = api
        self.reporter = reporter
    }

    func load(forceReload: Bool = false) async {
        if case .loaded = state, !forceReload {
            return
        }

        loadToken += 1
        let token = loadToken
        let hadContent = state.value != nil
        if !hadContent {
            state = .loading
        }

        do {
            let feed = try await api.feed()
            guard token == loadToken else { return }
            prayed.formUnion(feed.prayedToday)
            state = .loaded(feed)
        } catch {
            guard token == loadToken, !Self.isCancellation(error) else { return }
            report(error)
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

    /// A request by its id, for its own page.
    func request(_ id: HomePrayer.ID) -> PrayerItem? {
        guard let feed = state.value else { return nil }
        return ([feed.today].compactMap(\.self) + feed.requests).first { $0.id == id }
    }

    func hasPrayed(_ id: HomePrayer.ID) -> Bool {
        prayed.contains(id)
    }

    /// "I prayed": counts one more at once and tells the server. A second tap
    /// does nothing; if the server says no, the count goes back with a toast.
    func pray(_ id: HomePrayer.ID) async {
        guard !prayed.contains(id), !sending.contains(id), state.value != nil else { return }
        guard isOnline else {
            toast = .info(String(localized: "Connect to the internet to say you prayed."))
            return
        }
        sending.insert(id)
        defer { sending.remove(id) }
        prayed.insert(id)
        changeCount(of: id, by: 1)
        do {
            try await api.markPrayed(id)
        } catch {
            prayed.remove(id)
            changeCount(of: id, by: -1)
            report(error)
            toast = .error(String(localized: "Couldn't save. Try again."))
        }
    }

    // MARK: - Private

    private func changeCount(of id: HomePrayer.ID, by change: Int) {
        guard var feed = state.value else { return }
        let bump = { (prayer: inout HomePrayer) in
            if prayer.id == id {
                prayer.prayedCount = max(prayer.prayedCount + change, 0)
            }
        }
        if var today = feed.today {
            bump(&today.prayer)
            feed.today = today
        }
        if var nation = feed.nation {
            bump(&nation.prayer)
            feed.nation = nation
        }
        for index in feed.requests.indices {
            bump(&feed.requests[index].prayer)
        }
        state = .loaded(feed)
    }

    private func report(_ error: any Error) {
        if let error = error as? NetworkError, case .decoding = error {
            reporter.record(error, context: "Loading prayer")
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? NetworkError) == .cancelled
    }
}

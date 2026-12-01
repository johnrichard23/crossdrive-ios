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
    /// Items this person prayed for today (as the server last said) and ones
    /// still sending.
    private var prayed: Set<HomePrayer.ID> = []
    private var sending: Set<HomePrayer.ID> = []
    /// Items whose +1 shows on screen but isn't in the server's count yet.
    private var pendingBump: Set<HomePrayer.ID> = []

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
            apply(feed)
        } catch {
            guard token == loadToken, !Self.isCancellation(error) else { return }
            report(error, context: "Loading prayer")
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
    /// does nothing. If the server says no, the count goes back with a toast;
    /// if the reply was lost, the feed is reloaded and the server decides.
    func pray(_ id: HomePrayer.ID) async {
        guard !prayed.contains(id), !sending.contains(id), state.value != nil else { return }
        guard isOnline else {
            toast = .info(String(localized: "Connect to the internet to say you prayed."))
            return
        }
        sending.insert(id)
        prayed.insert(id)
        pendingBump.insert(id)
        changeCount(of: id, by: 1)
        do {
            try await api.markPrayed(id)
            sending.remove(id)
            pendingBump.remove(id)
        } catch {
            sending.remove(id)
            prayed.remove(id)
            if pendingBump.remove(id) != nil {
                changeCount(of: id, by: -1)
            }
            report(error, context: "Saying someone prayed")
            if Self.mayHaveReachedServer(error) {
                await load(forceReload: true)
            }
            if !prayed.contains(id) {
                toast = .error(String(localized: "Couldn't save. Try again."))
            }
        }
    }

    // MARK: - Private

    /// Takes a fresh feed: today's prayers are the server's, plus any still
    /// sending, whose +1 the server's count doesn't have yet.
    private func apply(_ feed: PrayFeed) {
        prayed = feed.prayedToday.union(sending)
        pendingBump = sending.subtracting(feed.prayedToday)
        state = .loaded(feed)
        for id in pendingBump {
            changeCount(of: id, by: 1)
        }
    }

    /// A lost reply or a timeout: the server may have saved it.
    private static func mayHaveReachedServer(_ error: any Error) -> Bool {
        switch error as? NetworkError {
        case .timeout, .unknown, .invalidResponse: true
        default: false
        }
    }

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

    /// Logs every failure but going offline, and reports a reply the app
    /// can't read: that's a bug, not the person's problem.
    private func report(_ error: any Error, context: String) {
        guard !error.isOffline, !Self.isCancellation(error) else { return }
        AppLog.network.error(
            "\(context, privacy: .public) failed: \(AppLog.summary(error), privacy: .public)"
        )
        if let error = error as? NetworkError, case .decoding = error {
            reporter.record(error, context: context)
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? NetworkError) == .cancelled
    }
}

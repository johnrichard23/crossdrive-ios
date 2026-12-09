import Observation

/// Which page is showing, and when onboarding is over. It never decides what
/// happens next: `onFinish` hands that to the coordinator.
@Observable @MainActor
final class OnboardingViewModel {
    let pages: [OnboardingPage]
    /// The page on screen. Bound to the pager, so swiping changes it too.
    var index = 0
    private(set) var isFinished = false

    /// Called once, with `true` when the last page's button asked to see the trips.
    private let onFinish: @MainActor (_ showingTrips: Bool) -> Void

    init(pages: [OnboardingPage], onFinish: @escaping @MainActor (_ showingTrips: Bool) -> Void) {
        self.pages = pages
        self.onFinish = onFinish
    }

    var isLastPage: Bool {
        index >= pages.count - 1
    }

    /// The last page has no Skip: its button is the way out.
    var showsSkip: Bool {
        !isLastPage
    }

    /// With no pages there is nothing to show: finish at once instead of
    /// leaving the user on an empty screen.
    func start() {
        if pages.isEmpty {
            finish()
        }
    }

    /// Continue to the next page, or leave from the last one towards the trips.
    func advance() {
        if isLastPage {
            end(showingTrips: true)
        } else {
            index += 1
        }
    }

    /// Skip: leave without going anywhere in particular.
    func finish() {
        end(showingTrips: false)
    }

    /// Safe to call twice (a double tap).
    private func end(showingTrips: Bool) {
        guard !isFinished else { return }
        isFinished = true
        onFinish(showingTrips)
    }
}

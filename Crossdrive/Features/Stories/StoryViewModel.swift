import DataLayer
import DesignSystem
import Observation
import UIKit

/// One story's page. Holds its loading state until the top photo is ready.
/// Shaped like `MinistryDetailViewModel`.
@Observable @MainActor
final class StoryViewModel {
    private(set) var state: LoadState<Story> = .loading
    /// The story is gone or was taken down (the server said not found).
    private(set) var isUnavailable = false
    /// The top photo, loaded before the page shows so it never pops in.
    private(set) var heroImage: UIImage?
    var toast: DSToast?

    private let repository: StoriesRepository
    private let reporter: any CrashReporter
    private let imageLoader: any ImageLoading
    private let mediaDeadline: @Sendable () async -> Void
    private let storyID: Story.ID
    private var loadToken = 0
    /// The address `heroImage` belongs to.
    private var heroURL: URL?
    /// The story came from the saved copy, so it is read again when possible.
    private var showsSavedCopy = false

    init(
        repository: StoriesRepository,
        storyID: Story.ID,
        imageLoader: any ImageLoading,
        reporter: any CrashReporter = NoCrashReporter(),
        mediaDeadline: @escaping @Sendable () async -> Void = {
            try? await Task.sleep(for: .seconds(3))
        }
    ) {
        self.repository = repository
        self.storyID = storyID
        self.imageLoader = imageLoader
        self.reporter = reporter
        self.mediaDeadline = mediaDeadline
    }

    /// Loads the story. With `heroPixels`, the loading state stays up until
    /// the top photo is ready too, but never longer than `mediaDeadline`.
    func load(heroPixels: Int? = nil, forceReload: Bool = false) async {
        if case .loaded = state, !forceReload, !showsSavedCopy {
            return
        }

        loadToken += 1
        let token = loadToken
        if state.value == nil {
            state = .loading
        }
        isUnavailable = false

        do {
            let (story, isSaved) = try await repository.story(id: storyID)
            guard token == loadToken else { return }
            showsSavedCopy = isSaved
            // A changed or withdrawn photo must not stay on the page.
            if story.coverURL != heroURL {
                heroImage = nil
                heroURL = story.coverURL
            }
            if let heroPixels, let url = story.coverURL, state.value == nil {
                await revealWithPhoto(story, url: url, pixels: heroPixels, token: token)
            } else {
                state = .loaded(story)
            }
        } catch {
            guard token == loadToken, !Self.isCancellation(error) else { return }
            report(error)
            if (error as? NetworkError)?.statusCode == 404 {
                isUnavailable = true
                state = .failed(error.userMessage)
            } else if state.value != nil {
                // A failed refresh keeps the story being read. A re-read of the
                // saved copy fails quietly, so coming back doesn't repeat the toast.
                if forceReload || !showsSavedCopy {
                    toast = .error(error.userMessage)
                }
            } else {
                state = error.isOffline ? .offline : .failed(error.userMessage)
            }
        }
    }

    /// The device is back online: retry what failed because it wasn't, and
    /// replace a saved copy with the server's.
    func connectionRestored(heroPixels: Int? = nil) async {
        switch state {
        case .offline, .failed: await load(heroPixels: heroPixels)
        case .loaded where showsSavedCopy: await load(heroPixels: heroPixels)
        case .loading, .loaded: break
        }
    }

    // MARK: - Private

    /// Too slow: the page shows at the deadline and the photo keeps loading.
    private func revealWithPhoto(_ story: Story, url: URL, pixels: Int, token: Int) async {
        let imageLoader = imageLoader
        await MediaGate.reveal(
            after: [{ [weak self] in
                let image = await imageLoader.image(for: url, maxPixels: pixels)
                await self?.showHero(image, of: url)
            }],
            deadline: mediaDeadline
        ) { [weak self] in
            guard let self, token == loadToken, state.value == nil else { return }
            state = .loaded(story)
        }
    }

    private func showHero(_ image: UIImage?, of url: URL) {
        if let image, url == heroURL {
            heroImage = image
        }
    }

    private func report(_ error: any Error) {
        if let error = error as? NetworkError, case .decoding = error {
            reporter.record(error, context: "Loading a story")
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? NetworkError) == .cancelled
    }
}

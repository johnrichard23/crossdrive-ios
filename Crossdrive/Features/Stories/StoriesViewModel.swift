import DataLayer
import DesignSystem
import Observation
import UIKit

/// The Stories list, newest first, a page at a time. Reads through the saved
/// copy, so it opens offline once it has loaded. Shaped like
/// `MinistriesViewModel`, with Home's wait for the first photo.
@Observable @MainActor
final class StoriesViewModel {
    private(set) var state: LoadState<[Story]> = .loading
    /// The first story's photo, ready before the list shows so it never pops in.
    private(set) var heroImage: UIImage?
    /// More stories are on the server.
    private(set) var hasMore = false
    /// The next page didn't arrive; the list offers to try again.
    private(set) var loadMoreFailed = false
    var toast: DSToast?

    private let repository: StoriesRepository
    private let imageLoader: any ImageLoading
    private let reporter: any CrashReporter
    private let mediaDeadline: @Sendable () async -> Void
    private var loadToken = 0
    private var nextCursor: String?
    /// The refresh a next page is being read for, so a newer one can ask again.
    private var loadingMoreToken: Int?
    /// Counts the lists received from the repository.
    private var listVersion = 0
    /// The list came from the saved copy, so it is read again when possible.
    private var showsSavedCopy = false
    /// Home was refreshed since the list loaded, so it may be older than Home's.
    @ObservationIgnored private var isStale = false
    /// The story view models open in the stack, so a re-render does not build
    /// a new one each time.
    @ObservationIgnored private var storyModels: [Story.ID: StoryViewModel] = [:]

    init(
        repository: StoriesRepository,
        imageLoader: any ImageLoading,
        reporter: any CrashReporter = NoCrashReporter(),
        mediaDeadline: @escaping @Sendable () async -> Void = {
            try? await Task.sleep(for: .seconds(3))
        }
    ) {
        self.repository = repository
        self.imageLoader = imageLoader
        self.reporter = reporter
        self.mediaDeadline = mediaDeadline
    }

    func load(heroPixels: Int? = nil, forceReload: Bool = false) async {
        if case .loaded = state, !forceReload, !showsSavedCopy, !isStale {
            return
        }

        loadToken += 1
        let token = loadToken
        let hadContent = state.value != nil
        if !hadContent {
            state = .loading
        }

        do {
            let page = try await repository.firstPage()
            guard token == loadToken else { return }
            nextCursor = page.nextCursor
            hasMore = page.nextCursor != nil
            showsSavedCopy = page.isSaved
            isStale = false
            loadMoreFailed = false
            listVersion += 1
            let heroURL = page.stories.first?.coverURL
            if let heroPixels, let heroURL, !hadContent {
                await MediaGate.reveal(
                    after: [heroLoad(heroURL, pixels: heroPixels, token: token)],
                    deadline: mediaDeadline
                ) { [weak self] in
                    guard let self, token == loadToken, state.value == nil else { return }
                    state = .loaded(page.stories)
                }
            } else {
                // A photo is kept only for the same story picture.
                if state.value?.first?.coverURL != heroURL {
                    heroImage = nil
                }
                state = .loaded(page.stories)
                if let heroPixels, let heroURL, heroImage == nil {
                    await heroLoad(heroURL, pixels: heroPixels, token: token)()
                }
            }
        } catch {
            guard token == loadToken, !Self.isCancellation(error) else { return }
            report(error)
            loadFailed(error, hadContent: hadContent, forceReload: forceReload)
        }
    }

    /// Changes whenever the next page should be asked for again.
    var pageRequest: String {
        "\(listVersion) \(nextCursor ?? "")"
    }

    /// The next page, added below. One at a time; a refresh that starts
    /// meanwhile wins, and the late page is dropped.
    func loadMore() async {
        guard let cursor = nextCursor, loadingMoreToken != loadToken, state.value != nil
        else { return }
        let token = loadToken
        loadingMoreToken = token
        loadMoreFailed = false
        defer {
            if loadingMoreToken == token {
                loadingMoreToken = nil
            }
        }
        do {
            let page = try await repository.page(after: cursor)
            guard token == loadToken, let current = state.value else { return }
            let known = Set(current.map(\.id))
            state = .loaded(current + page.stories.filter { !known.contains($0.id) })
            nextCursor = page.nextCursor
            hasMore = page.nextCursor != nil
        } catch {
            guard token == loadToken, !Self.isCancellation(error) else { return }
            report(error)
            loadMoreFailed = true
            toast = .error(error.userMessage)
        }
    }

    /// The device is back online: retry what failed because it wasn't, and
    /// replace a saved list with the server's.
    func connectionRestored(heroPixels: Int? = nil) async {
        switch state {
        case .offline, .failed, .loaded: await load(heroPixels: heroPixels)
        case .loading: break
        }
    }

    /// Home was refreshed: read the list again the next time it opens.
    func homeRefreshed() {
        isStale = true
    }

    /// The one view model for the story `id`, made the first time it is asked for.
    func storyViewModel(for id: Story.ID) -> StoryViewModel {
        if let cached = storyModels[id] {
            return cached
        }
        let model = StoryViewModel(
            repository: repository,
            storyID: id,
            imageLoader: imageLoader,
            reporter: reporter
        )
        storyModels[id] = model
        return model
    }

    /// Frees the view models of stories that are no longer in the stack.
    func openStoriesChanged(to ids: [Story.ID]) {
        storyModels = storyModels.filter { ids.contains($0.key) }
    }

    // MARK: - Private

    private func loadFailed(_ error: any Error, hadContent: Bool, forceReload: Bool) {
        guard hadContent else {
            state = error.isOffline ? .offline : .failed(error.userMessage)
            return
        }
        // A next page in flight was dropped when this refresh began; ask again.
        listVersion += 1
        // A re-read of the saved list fails quietly, so coming back doesn't
        // repeat the toast.
        if forceReload || !showsSavedCopy {
            toast = .error(error.userMessage)
        }
    }

    private func heroLoad(_ url: URL, pixels: Int, token: Int) -> @Sendable () async -> Void {
        let imageLoader = imageLoader
        return { [weak self] in
            let image = await imageLoader.image(for: url, maxPixels: pixels)
            await self?.showHero(image, token: token)
        }
    }

    private func showHero(_ image: UIImage?, token: Int) {
        if let image, token == loadToken {
            heroImage = image
        }
    }

    private func report(_ error: any Error) {
        if let error = error as? NetworkError, case .decoding = error {
            reporter.record(error, context: "Loading stories")
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? NetworkError) == .cancelled
    }
}

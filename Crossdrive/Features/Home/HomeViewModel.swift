import DataLayer
import DesignSystem
import Observation
import UIKit

/// Home's view model, shaped like `SampleListViewModel`: stale-response guard,
/// load-once guard, and a refresh that keeps the content on screen.
@Observable @MainActor
final class HomeViewModel {
    private(set) var state: LoadState<HomeSummary> = .loading
    /// The next trip's photo and the film card's photo, decoded at the size shown.
    private(set) var tripImage: UIImage?
    private(set) var storyImage: UIImage?
    /// The earlier stories' tile photos, by address.
    private(set) var tileImages: [URL: UIImage] = [:]
    var toast: DSToast?

    /// Where the photos are shown, so they are ready before the screen appears.
    struct MediaLayout: Equatable, Sendable {
        var tripSize: CGSize
        var storySize: CGSize
        var scale: CGFloat
        /// The width of the story section.
        var tileRowWidth: CGFloat = 360
        /// At accessibility text sizes the covers stack, each taking the whole row.
        var stacksTiles = false

        /// One earlier story's picture.
        var coverSize: CGSize {
            let cover = HomeStories.coverSize
            return CGSize(width: stacksTiles ? tileRowWidth : cover.width, height: cover.height)
        }

        /// The size a cover's photo is decoded for: photos are mostly landscape,
        /// so filling a tall cover takes a picture wider than the cover.
        var coverDecodeSize: CGSize {
            CGSize(width: max(coverSize.width, coverSize.height * 1.5), height: coverSize.height)
        }
    }

    private let api: HomeAPI
    private let eventsAPI: EventsAPI
    private let snapshotter: any MapSnapshotting
    private let reporter: any CrashReporter
    private let imageLoader: any ImageLoading
    private let mediaDeadline: @Sendable () async -> Void
    private var loadToken = 0
    /// The size the newest photo loads were made for. A photo made for an older
    /// size that arrives late is dropped, so it can't replace a sharper one.
    @ObservationIgnored private var mediaInUse: MediaLayout?
    /// The detail view models for the trips open in Home's stack, so a re-render
    /// does not build a new one each time.
    @ObservationIgnored private var detailModels: [Event.ID: EventDetailViewModel] = [:]

    init(
        api: HomeAPI,
        eventsAPI: EventsAPI,
        imageLoader: any ImageLoading,
        snapshotter: any MapSnapshotting,
        reporter: any CrashReporter = NoCrashReporter(),
        mediaDeadline: @escaping @Sendable () async -> Void = {
            try? await Task.sleep(for: .seconds(3))
        }
    ) {
        self.api = api
        self.eventsAPI = eventsAPI
        self.snapshotter = snapshotter
        self.imageLoader = imageLoader
        self.reporter = reporter
        self.mediaDeadline = mediaDeadline
    }

    /// Loads Home. With `media`, the loading state stays up until the photos
    /// are ready too (3 seconds at most), so nothing pops in after the screen shows.
    func load(media: MediaLayout? = nil, forceReload: Bool = false) async {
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
            let summary = try await api.home()
            guard token == loadToken else { return }
            if let media, !hadContent {
                await revealWhenMediaIsReady(summary, media: media, token: token)
            } else {
                show(summary)
                if let media {
                    await loadImages(of: summary, media: media, token: token)
                }
            }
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

    /// The one view model for the trip `id`, made the first time it is asked for.
    func detailViewModel(for id: Event.ID) -> EventDetailViewModel {
        if let cached = detailModels[id] {
            return cached
        }
        let model = EventDetailViewModel(
            api: eventsAPI,
            eventID: id,
            imageLoader: imageLoader,
            snapshotter: snapshotter,
            reporter: reporter
        )
        detailModels[id] = model
        return model
    }

    /// Frees the view models of trips that are no longer in the stack.
    func openTripsChanged(to ids: [Event.ID]) {
        detailModels = detailModels.filter { ids.contains($0.key) }
    }

    /// The screen's size changed: make the photos again at the new size.
    func refreshImages(media: MediaLayout) async {
        guard let summary = state.value else { return }
        await loadImages(of: summary, media: media, token: loadToken)
    }

    /// The device is back online: retry what failed because it wasn't.
    func connectionRestored(media: MediaLayout? = nil) async {
        switch state {
        case .offline, .failed: await load(media: media)
        case .loading, .loaded: break
        }
    }

    // MARK: - Media

    private func revealWhenMediaIsReady(
        _ summary: HomeSummary,
        media: MediaLayout,
        token: Int
    ) async {
        await MediaGate.reveal(
            after: imageLoads(of: summary, media: media, token: token),
            deadline: mediaDeadline
        ) { [weak self] in
            guard let self, token == loadToken, state.value == nil else { return }
            show(summary)
        }
    }

    /// A refresh keeps the screen up and only swaps the photos when they arrive.
    private func loadImages(of summary: HomeSummary, media: MediaLayout, token: Int) async {
        await withTaskGroup(of: Void.self) { group in
            for load in imageLoads(of: summary, media: media, token: token) {
                group.addTask { await load() }
            }
        }
    }

    private func imageLoads(
        of summary: HomeSummary,
        media: MediaLayout,
        token: Int
    ) -> [@Sendable () async -> Void] {
        mediaInUse = media
        let loader = imageLoader
        var loads: [@Sendable () async -> Void] = []
        if let url = summary.trip?.event.heroImageURL {
            let pixels = ImageDownsampler.maxPixels(for: media.tripSize, scale: media.scale)
            loads.append { [weak self] in
                let image = await loader.image(for: url, maxPixels: pixels)
                await self?.setTripImage(image, token: token, media: media)
            }
        }
        if let url = summary.latestStory?.imageURL {
            let pixels = ImageDownsampler.maxPixels(for: media.storySize, scale: media.scale)
            loads.append { [weak self] in
                let image = await loader.image(for: url, maxPixels: pixels)
                await self?.setStoryImage(image, token: token, media: media)
            }
        }
        let tilePixels = ImageDownsampler.maxPixels(
            for: media.coverDecodeSize,
            scale: media.scale
        )
        for url in Set(summary.earlierStories.compactMap(\.imageURL)) {
            loads.append { [weak self] in
                let image = await loader.image(for: url, maxPixels: tilePixels)
                await self?.setTileImage(image, at: url, token: token, media: media)
            }
        }
        return loads
    }

    /// A photo that arrives after a newer load began, or that was made for an
    /// older size, is out of date: drop it.
    private func setTripImage(_ image: UIImage?, token: Int, media: MediaLayout) {
        if let image, token == loadToken, media == mediaInUse {
            tripImage = image
        }
    }

    private func setStoryImage(_ image: UIImage?, token: Int, media: MediaLayout) {
        if let image, token == loadToken, media == mediaInUse {
            storyImage = image
        }
    }

    private func setTileImage(_ image: UIImage?, at url: URL, token: Int, media: MediaLayout) {
        if let image, token == loadToken, media == mediaInUse {
            tileImages[url] = image
        }
    }

    private func show(_ summary: HomeSummary) {
        // A tile that left the reply takes its photo with it.
        let tileURLs = Set(summary.earlierStories.compactMap(\.imageURL))
        tileImages = tileImages.filter { tileURLs.contains($0.key) }
        // A photo is only kept for the same address: a different or missing
        // one clears it, so the card never shows another trip's picture.
        if let previous = state.value {
            if previous.trip?.event.heroImageURL != summary.trip?.event.heroImageURL {
                tripImage = nil
            }
            if previous.latestStory?.imageURL != summary.latestStory?.imageURL {
                storyImage = nil
            }
        }
        state = .loaded(summary)
    }

    /// A reply the app can't read is a bug, not the user's problem: report it.
    private func report(_ error: any Error) {
        if let error = error as? NetworkError, case .decoding = error {
            reporter.record(error, context: "Loading Home")
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        error is CancellationError || (error as? NetworkError) == .cancelled
    }
}

import DataLayer
import DesignSystem
import SwiftUI

/// Stories: every mission story, newest first. The newest is a large card;
/// the rest are rows that say whether they hold a film or photos.
struct StoriesView: View {
    @State private var viewModel: StoriesViewModel
    /// A story whose only content is a film, open in Safari.
    @State private var film: Story?
    @State private var containerWidth: CGFloat = 0
    private let onSeeNextTrip: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.isOnline) private var isOnline
    @Environment(\.displayScale) private var displayScale
    @Environment(\.horizontalSizeClass) private var sizeClass

    init(viewModel: StoriesViewModel, onSeeNextTrip: @escaping () -> Void) {
        _viewModel = State(initialValue: viewModel)
        self.onSeeNextTrip = onSeeNextTrip
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(theme.background)
            .navigationTitle("Stories")
            .navigationBarTitleDisplayMode(.large)
            .toolbar(.visible, for: .navigationBar)
            .dsToast($viewModel.toast)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { containerWidth = $0 }
            .task(id: containerWidth > 0) {
                guard containerWidth > 0 else { return }
                await viewModel.load(heroPixels: heroPixels)
            }
            .onChange(of: isOnline) { _, isOnline in
                if isOnline {
                    Task { await viewModel.connectionRestored(heroPixels: heroPixels) }
                }
            }
            .sheet(item: $film) { story in
                if let url = story.film?.url {
                    SafariView(url: url).ignoresSafeArea()
                }
            }
    }

    private var heroPixels: Int {
        let width = containerWidth - 2 * theme.spacing.screenMargin(for: sizeClass)
        return ImageDownsampler.maxPixels(
            for: CGSize(width: max(width, 0), height: StoryFeatureCard.photoHeight),
            scale: displayScale
        )
    }

    // MARK: - States

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            ScrollView {
                StoriesSkeleton().screenMargins()
            }
            .scrollDisabled(true)
        case let .loaded(stories) where stories.isEmpty:
            DSStateView(
                String(localized: "No stories yet."),
                message: String(
                    localized: "New stories come after each trip, camp and conference."
                ),
                systemImage: "book",
                actionTitle: String(localized: "See the next trip"),
                action: onSeeNextTrip
            )
            .offlineNote()
        case let .loaded(stories):
            list(stories).offlineNote()
        case .failed:
            DSStateView.error(
                message: String(localized: "Check your connection, then try again."),
                title: String(localized: "Couldn't load stories")
            ) {
                Task { await viewModel.load(heroPixels: heroPixels) }
            }
        case .offline:
            DSStateView.offline { Task { await viewModel.load(heroPixels: heroPixels) } }
        }
    }

    private func list(_ stories: [Story]) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let first = stories.first {
                    opener(first) {
                        StoryFeatureCard(
                            story: first,
                            photo: viewModel.heroImage,
                            isOnline: isOnline
                        )
                    }
                }
                ForEach(stories.dropFirst()) { story in
                    opener(story) { StoryRow(story: story, isOnline: isOnline) }
                }
                footer
            }
            .screenMargins()
            .padding(.bottom, theme.spacing.groupGap)
        }
        .refreshable { await viewModel.load(heroPixels: heroPixels, forceReload: true) }
    }

    /// While more are on the server, the next page loads as this comes into view.
    @ViewBuilder private var footer: some View {
        if viewModel.loadMoreFailed {
            Button("Try again") { Task { await viewModel.loadMore() } }
                .buttonStyle(.ds(.outline, size: .regular))
                .padding(.top, 8)
        } else if viewModel.hasMore {
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: DesignSystem.minTapTarget)
                .task(id: viewModel.pageRequest) { await viewModel.loadMore() }
        } else {
            Text("New stories come after each trip, camp and conference.")
                .textRole(.subheadline)
                .foregroundStyle(theme.labelSecondary)
                .padding(.top, 8)
        }
    }

    /// A story with a page pushes it; a film alone opens in Safari.
    @ViewBuilder
    private func opener(_ story: Story, @ViewBuilder label: () -> some View) -> some View {
        switch story.opening {
        // shortcut: photos alone open the page with the first photo; switch to the photo viewer once it is built.
        case .page, .photos:
            NavigationLink(value: EventsRoute.story(story.id), label: label)
                .buttonStyle(.plain)
        case .film:
            Button(action: { film = story }, label: label)
                .buttonStyle(.undimmed)
                .disabled(!isOnline)
        }
    }
}

// MARK: - Previews: one per state

@MainActor
private func previewScreen(
    _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
) -> some View {
    NavigationStack {
        StoriesView(
            viewModel: StoriesViewModel(
                repository: StoriesRepository(
                    api: StoriesAPI(client: StubHTTPClient(handler)),
                    store: InMemoryStore()
                ),
                imageLoader: URLSessionImageLoader()
            ),
            onSeeNextTrip: {}
        )
    }
    .theme(.crossdrive)
}

#Preview("Loaded") {
    previewScreen(SampleStub.handle)
}

#Preview("Loading") {
    previewScreen { _ in
        try await Task.sleep(for: .seconds(3600))
        return .json("{}")
    }
}

#Preview("Empty") {
    previewScreen { _ in .json(#"{"items": []}"#) }
}

#Preview("Error") {
    previewScreen { _ in .json("{}", status: 500) }
}

#Preview("Offline") {
    previewScreen { _ in throw NetworkError.noConnection }
}

#Preview("Next page failed") {
    previewScreen { endpoint in
        if endpoint.query.contains(where: { $0.name == "cursor" }) {
            return .json("{}", status: 500)
        }
        return .json(#"""
        {"items": [{"id": "s", "title": "Kwento ng Behia", "summary": "A weekend on Bagatao.",
        "publishedAt": "2026-11-20T08:00:00Z", "paragraphs": ["Text"]}], "nextCursor": "page-2"}
        """#)
    }
}

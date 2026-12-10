import DataLayer
import DesignSystem
import SwiftUI

/// One mission story: the photo, title and byline, the story itself, the
/// quote, the film and the next trip to the same place.
struct StoryView: View {
    @State private var viewModel: StoryViewModel
    @State private var isWatching = false
    @State private var viewing: PhotoSelection?
    @State private var containerWidth: CGFloat = 0
    @State private var showsStatusBackdrop = false

    @Environment(\.theme) private var theme
    @Environment(\.isOnline) private var isOnline
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.dismiss) private var dismiss

    init(viewModel: StoryViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        content
            .background(theme.background)
            .overlay(alignment: .top) {
                if showsStatusBackdrop {
                    StatusBackdrop(rowHeight: dynamicTypeSize.isAccessibilitySize ? 96 : 60)
                }
            }
            .overlay(alignment: .top) { backButton }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar(.hidden, for: .tabBar)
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
            .fullScreenCover(item: $viewing) { selection in
                if let story = viewModel.state.value {
                    PhotoViewer(story: story, startIndex: selection.index).offlineNote()
                }
            }
            .sheet(isPresented: $isWatching) {
                if let url = viewModel.state.value?.film?.url {
                    SafariView(url: url).ignoresSafeArea()
                }
            }
    }

    private var heroPixels: Int {
        ImageDownsampler.maxPixels(
            for: CGSize(width: containerWidth, height: StoryHero.height),
            scale: displayScale
        )
    }

    /// How far the page scrolls before the title reaches the back button.
    private var backdropOffset: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 12 : StoryHero.height - 200
    }

    // MARK: - States

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            StorySkeleton()
        case let .loaded(story):
            page(story).offlineNote()
        case .failed where viewModel.isUnavailable:
            DSStateView(
                String(localized: "This story isn't available."),
                // Opened from Home or from Stories, so the way back names neither.
                message: String(localized: "It may have been taken down."),
                systemImage: "book",
                actionTitle: String(localized: "Go back"),
                action: { dismiss() }
            )
        case .failed:
            DSStateView.error(
                message: String(localized: "Check your connection, then try again."),
                title: String(localized: "Couldn't load this story")
            ) {
                Task { await viewModel.load(heroPixels: heroPixels) }
            }
        case .offline:
            DSStateView.offline { Task { await viewModel.load(heroPixels: heroPixels) } }
        }
    }

    private var backButton: some View {
        HStack {
            Button { dismiss() } label: {
                DSIcon(.chevronLeft, role: .body)
                    .foregroundStyle(theme.labelPrimary)
                    .padding(10)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(theme.surface, in: Circle())
                    .shadow(color: .black.opacity(0.16), radius: 3, y: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Back"))
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    // MARK: - Page

    private func page(_ story: Story) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScrollOffsetMarker()
                StoryHero(story: story, image: viewModel.heroImage)
                VStack(alignment: .leading, spacing: 14) {
                    if !story.paragraphs.isEmpty {
                        StoryBody(paragraphs: story.paragraphs)
                    }
                    if let quote = story.quote {
                        StoryQuote(quote: quote, caption: story.quoteCaption)
                    }
                    if story.film != nil {
                        StoryFilmCard(credit: story.filmCredit, isOnline: isOnline) {
                            isWatching = true
                        }
                    }
                    if StoryPhotoGrid.shows(photoCount: story.photos.count) {
                        StoryPhotoGrid(photos: story.photos) { viewing = PhotoSelection(index: $0) }
                    }
                    if let trip = story.nextTrip {
                        StoryNextTripCard(trip: trip)
                    }
                }
                .multilineTextAlignment(.leading)
                .screenMargins()
                .padding(.top, 20)
                .padding(.bottom, theme.spacing.groupGap)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    theme.background,
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: StoryHero.sheetRadius,
                        topTrailingRadius: StoryHero.sheetRadius,
                        style: .continuous
                    )
                )
                .padding(.top, -StoryHero.sheetRadius)
            }
        }
        .ignoresSafeArea(edges: .top)
        .statusBackdropOnScroll($showsStatusBackdrop, after: backdropOffset)
        .refreshable { await viewModel.load(heroPixels: heroPixels, forceReload: true) }
    }
}

// MARK: - Previews: one per state

@MainActor
private func previewScreen(
    id: Story.ID = "behia-story",
    _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
) -> some View {
    NavigationStack {
        StoryView(
            viewModel: StoryViewModel(
                repository: StoriesRepository(
                    api: StoriesAPI(client: StubHTTPClient(handler)),
                    store: InMemoryStore()
                ),
                storyID: id,
                imageLoader: URLSessionImageLoader()
            )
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

#Preview("Unavailable") {
    previewScreen(id: "taken-down", SampleStub.handle)
}

#Preview("Error") {
    previewScreen { _ in .json("{}", status: 500) }
}

#Preview("Offline") {
    previewScreen { _ in throw NetworkError.noConnection }
}

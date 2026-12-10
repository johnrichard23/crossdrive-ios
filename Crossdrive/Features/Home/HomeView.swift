import DataLayer
import DesignSystem
import SwiftUI

/// Home: the next trip as a card, then the latest mission story.
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    private let stories: StoriesViewModel
    /// The screen's width, known before anything shows, so the photos can be
    /// made ready at their real size while the skeleton is up.
    @State private var containerWidth: CGFloat = 0
    @Binding private var path: [EventsRoute]
    private let makeTripScreen: (EventsRoute) -> TripScreen
    /// "See other trips" on a cancelled trip: opens Events at the open trips.
    private let onSeeOtherTrips: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.isOnline) private var isOnline
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var sizeClass

    init(
        viewModel: HomeViewModel,
        stories: StoriesViewModel,
        makeTripScreen: @escaping (EventsRoute) -> TripScreen,
        path: Binding<[EventsRoute]>,
        onSeeOtherTrips: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: viewModel)
        self.stories = stories
        self.makeTripScreen = makeTripScreen
        self.onSeeOtherTrips = onSeeOtherTrips
        _path = path
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                header
                content
            }
            .background(theme.background)
            .toolbar(.hidden, for: .navigationBar)
            // The back button's title on the screens pushed from here.
            .navigationTitle("Home")
            .navigationDestination(for: EventsRoute.self) { route in
                switch route {
                case let .detail(id):
                    EventDetailView(
                        viewModel: viewModel.detailViewModel(for: id),
                        // Opened from a story's next-trip card, back leads to the story.
                        source: path.first == route ? .home : .story,
                        onOpenTrip: { path.append(.myTrip(id)) },
                        onSeeOtherTrips: onSeeOtherTrips
                    )
                case .stories:
                    StoriesView(viewModel: stories, onSeeNextTrip: { path.removeAll() })
                case let .story(id):
                    StoryView(viewModel: stories.storyViewModel(for: id))
                case .myTrip, .schedule, .activity:
                    makeTripScreen(route)
                }
            }
        }
        .dsToast($viewModel.toast)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { containerWidth = $0 }
        .task(id: containerWidth > 0) {
            guard containerWidth > 0 else { return }
            await viewModel.load(media: mediaLayout)
        }
        .onChange(of: isOnline) { _, isOnline in
            if isOnline {
                Task { await viewModel.connectionRestored(media: mediaLayout) }
            }
        }
        .onChange(of: path) { _, routes in
            viewModel.openTripsChanged(to: routes.compactMap { route in
                if case let .detail(id) = route {
                    id
                } else {
                    nil
                }
            })
            stories.openStoriesChanged(to: routes.compactMap { route in
                if case let .story(id) = route {
                    id
                } else {
                    nil
                }
            })
        }
        // Width or text size: tiles change size at accessibility text sizes.
        .onChange(of: mediaLayout) { _, _ in
            Task { await viewModel.refreshImages(media: mediaLayout) }
        }
    }

    // MARK: - Layout

    private var contentWidth: CGFloat {
        max(containerWidth - 2 * theme.spacing.screenMargin(for: sizeClass), 0)
    }

    private var storyHeight: CGFloat {
        300
    }

    private var mediaLayout: HomeViewModel.MediaLayout {
        HomeViewModel.MediaLayout(
            tripSize: CGSize(width: contentWidth, height: HomeTripCard.photoHeight),
            storySize: CGSize(width: contentWidth, height: storyHeight),
            scale: displayScale,
            tileRowWidth: contentWidth,
            stacksTiles: dynamicTypeSize.isAccessibilitySize
        )
    }

    private var header: some View {
        HStack {
            NavigationLink {
                AboutView()
            } label: {
                Image("Logo/Lockup")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 32)
                    .frame(minHeight: DesignSystem.minTapTarget)
                    // `.plain` hit-tests only drawn pixels; this makes all 44 pt tappable.
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("CrossDrive Missions"))
            .accessibilityHint(Text("Opens About"))
            Spacer()
        }
        .screenMargins()
        .padding(.top, 8)
    }

    // MARK: - States

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            skeleton
        case let .loaded(summary):
            feed(summary).offlineNote()
        case .failed:
            DSStateView.error(message: "Check your connection, then try again.") {
                Task { await viewModel.load(media: mediaLayout) }
            }
        case .offline:
            DSStateView.offline { Task { await viewModel.load(media: mediaLayout) } }
        }
    }

    private var skeleton: some View {
        HomeSkeleton()
    }

    private func feed(_ summary: HomeSummary) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                tripSection(summary.trip)
                if summary.latestStory != nil || !summary.earlierStories.isEmpty {
                    HomeStories(
                        story: summary.latestStory,
                        earlier: summary.earlierStories,
                        photo: viewModel.storyImage,
                        tilePhotos: viewModel.tileImages,
                        height: storyHeight,
                        onOpen: { path.append(.story($0)) },
                        onSeeAll: { path.append(.stories) }
                    )
                }
            }
            .screenMargins()
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .refreshable {
            await viewModel.load(media: mediaLayout, forceReload: true)
            stories.homeRefreshed()
        }
    }

    private func tripSection(_ trip: HomeTrip?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let trip {
                Text(trip.isYourEvent ? "Your event" : "Next event")
                    .textRole(.title3, emphasized: true)
                    .accessibilityAddTraits(.isHeader)
                HomeTripCard(
                    trip: trip,
                    photo: viewModel.tripImage,
                    onOpenTrip: { path.append(.detail(trip.event.id)) },
                    onOpenMyTrip: { path.append(.myTrip(trip.event.id)) },
                    onSeeOtherTrips: onSeeOtherTrips
                )
            } else {
                HomeNoTripCard()
            }
        }
    }
}

import DataLayer
import DesignSystem
import SwiftUI

/// One trip: photo, the facts that help a guest decide, and a pinned bar. What
/// shows comes from the trip, so a mainland trip and an island trip use the
/// same screen. The order follows the questions a guest asks: where, why, what
/// it covers, what I would do, what to bring.
struct EventDetailView: View {
    @State private var viewModel: EventDetailViewModel
    private let source: EventDetailSource
    private let onOpenTrip: () -> Void
    /// "See other trips" on a cancelled trip.
    private let onSeeOtherTrips: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accountGate) private var accountGate
    @Environment(\.isOnline) private var isOnline
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// The size the map is shown at; set by the map section once it is laid out.
    @State private var mapSize: CGSize = .zero
    /// The screen's width, known before anything is shown, so the photo and the
    /// map can be made ready at their real size while the skeleton is up.
    @State private var containerWidth: CGFloat = 0
    /// True once the photo has scrolled away, so the status bar gets a backing.
    @State private var showsStatusBackdrop = false
    /// The registration sheet, while it is up.
    @State private var registration: RegistrationViewModel?
    /// "Go to My trip" was tapped: open it once the sheet has gone, since a
    /// push made while a sheet is closing can be dropped.
    @State private var opensTripAfterSheet = false

    init(
        viewModel: EventDetailViewModel,
        source: EventDetailSource = .events,
        onOpenTrip: @escaping () -> Void = {},
        onSeeOtherTrips: @escaping () -> Void = {}
    ) {
        _viewModel = State(initialValue: viewModel)
        self.source = source
        self.onOpenTrip = onOpenTrip
        self.onSeeOtherTrips = onSeeOtherTrips
    }

    var body: some View {
        content
            .background(theme.background)
            .overlay(alignment: .top) { statusBackdrop }
            .overlay(alignment: .top) { floatingButtons }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar(.hidden, for: .tabBar)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { containerWidth = $0 }
            .task(id: containerWidth > 0) {
                guard containerWidth > 0 else { return }
                await viewModel.load(media: mediaLayout)
            }
            .task(id: MapRequest(
                size: mapSize,
                scale: displayScale,
                isDark: colorScheme == .dark
            )) {
                await viewModel.loadMap(
                    size: mapSize,
                    scale: displayScale,
                    isDark: colorScheme == .dark
                )
            }
            .onChange(of: isOnline) { _, isOnline in
                if isOnline {
                    Task { await viewModel.connectionRestored(media: mediaLayout) }
                }
            }
            .sheet(item: $registration, onDismiss: {
                if opensTripAfterSheet {
                    opensTripAfterSheet = false
                    onOpenTrip()
                }
            }, content: { model in
                RegistrationView(viewModel: model) { registered in
                    opensTripAfterSheet = registered
                    registration = nil
                    if registered {
                        Task { await viewModel.load(media: mediaLayout, forceReload: true) }
                    }
                }
            })
    }

    /// Register: a guest signs in first. The trip is read again before the
    /// steps open, so they start from the latest slots, and someone who turns
    /// out to have joined already (seen once signed in) is not asked twice.
    private func register(_ detail: EventDetail) {
        accountGate(for: detail.event.gateTrip) {
            Task {
                await viewModel.load(media: mediaLayout, forceReload: true)
                guard let fresh = viewModel.state.value,
                      fresh.bar == .register || fresh.bar == .full
                else { return }
                registration = viewModel.registrationViewModel(for: fresh)
            }
        }
    }

    private struct MapRequest: Equatable {
        var size: CGSize
        var scale: CGFloat
        var isDark: Bool
    }

    // MARK: - States

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            skeleton
        case let .loaded(detail):
            detailScreen(detail)
        case .failed where viewModel.isUnavailable:
            DSStateView(
                "This trip isn't available.",
                message: "It may be closed or taken down. See the trips that are open.",
                systemImage: "calendar",
                actionTitle: source.unavailableActionTitle,
                action: { dismiss() }
            )
        case .failed:
            DSStateView.error(message: "Check your connection, then try again.") {
                Task { await viewModel.load(media: mediaLayout) }
            }
        case .offline:
            DSStateView.offline { Task { await viewModel.load(media: mediaLayout) } }
        }
    }

    /// The shape of the loaded screen: photo, band, then a few cards.
    private var skeleton: some View {
        ScrollView {
            VStack(spacing: theme.spacing.groupGap) {
                Rectangle().fill(theme.surfacePressed).frame(height: heroHeight)
                VStack(spacing: theme.spacing.groupGap) {
                    ForEach(0 ..< 3, id: \.self) { _ in DSSkeletonCard() }
                }
                .screenMargins()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Loading"))
        }
        .ignoresSafeArea(.container, edges: .top)
    }

    // MARK: - Floating buttons

    @ViewBuilder private var statusBackdrop: some View {
        if showsStatusBackdrop {
            StatusBackdrop(rowHeight: buttonRowHeight)
        }
    }

    /// The height of the back and share row: the 44 pt buttons grow with the text
    /// size, plus the padding above and below them.
    private var buttonRowHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 96 : 60
    }

    private var floatingButtons: some View {
        HStack {
            floatingButton(
                label: source.backLabel,
                action: { dismiss() },
                icon: { DSIcon(.chevronLeft, role: .body) }
            )
            Spacer()
            if let event = viewModel.state.value?.event {
                ShareLink(item: "\(event.title), \(event.dateRangeLabel)") {
                    floatingIcon { DSIcon(.share, role: .body) }
                }
                .accessibilityLabel(Text("Share this trip"))
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

    private func floatingButton(
        label: LocalizedStringKey,
        action: @escaping () -> Void,
        @ViewBuilder icon: () -> some View
    ) -> some View {
        Button(action: action) { floatingIcon(icon) }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(label))
    }

    private func floatingIcon(@ViewBuilder _ icon: () -> some View) -> some View {
        icon()
            .foregroundStyle(theme.labelPrimary)
            .padding(10)
            .frame(minWidth: 44, minHeight: 44)
            .background(theme.surface, in: Circle())
            .overlay(Circle().stroke(theme.border.opacity(0.5), lineWidth: 1))
            .shadow(color: .black.opacity(0.16), radius: 3, y: 2)
    }

    // MARK: - Detail

    /// Space between sections: clearly more than the space inside one, so each
    /// section reads as its own group.
    private static let sectionGap: CGFloat = 40

    private var heroHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 620 : 340
    }

    /// Where the photo and the map will sit, from the screen width.
    private var mediaLayout: EventDetailViewModel.MediaLayout? {
        guard containerWidth > 0 else { return nil }
        let margin = theme.spacing.screenMargin(for: sizeClass)
        return EventDetailViewModel.MediaLayout(
            heroSize: CGSize(width: containerWidth, height: heroHeight),
            mapSize: CGSize(width: containerWidth - margin * 2, height: EventMapSection.height),
            scale: displayScale,
            isDark: colorScheme == .dark
        )
    }

    private func detailScreen(_ detail: EventDetail) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScrollOffsetMarker()
                EventHero(event: detail.event, height: heroHeight, image: viewModel.heroImage)
                if !detail.bandStats.isEmpty {
                    EventBand(stats: detail.bandStats)
                }
                VStack(alignment: .leading, spacing: Self.sectionGap) {
                    sections(detail)
                    if dynamicTypeSize.isAccessibilitySize {
                        EventPinnedBar(
                            detail: detail,
                            onRegister: { register(detail) },
                            onOpenTrip: onOpenTrip,
                            onSeeOtherTrips: onSeeOtherTrips
                        )
                        .padding(.horizontal, -theme.spacing.screenMarginCompact)
                    }
                }
                .screenMargins()
                .padding(.top, 32)
                .padding(.bottom, Self.sectionGap)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .statusBackdropOnScroll($showsStatusBackdrop, after: heroHeight - 80)
        .offlineNote()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // At accessibility sizes the bar would fill the screen, so it scrolls with the page.
            if !dynamicTypeSize.isAccessibilitySize {
                EventPinnedBar(
                    detail: detail,
                    onRegister: { register(detail) },
                    onOpenTrip: onOpenTrip,
                    onSeeOtherTrips: onSeeOtherTrips
                )
                .background(.regularMaterial)
                .overlay(alignment: .top) { Rectangle().fill(theme.separator).frame(height: 1) }
            }
        }
    }

    /// The order and the parts come from the trip's state (`EventDetail.sections`).
    private func sections(_ detail: EventDetail) -> some View {
        ForEach(detail.sections, id: \.self) { section in
            switch section {
            case .going: going(detail)
            case .pendingNote: TripPendingNote()
            case .cancelledNote: cancelledNote(detail)
            case .bring: bring(detail)
            case .map: map(detail)
            case .covers: covers(detail)
            case .why: why(detail)
            case .roles: roles(detail)
            }
        }
    }

    // MARK: - Sections

    private func going(_ detail: EventDetail) -> some View {
        TimelineView(.everyMinute) { context in
            EventGoingCard(
                meetup: detail.meetup,
                day: detail.event.startDayLabel,
                countdown: detail.event.countdown(now: context.date),
                waiverSigned: detail.registration?.waiverSigned ?? false,
                onOpenTrip: onOpenTrip
            )
        }
    }

    @ViewBuilder
    private func cancelledNote(_ detail: EventDetail) -> some View {
        if case let .cancelled(note) = detail.bar {
            TripCancelledNote(title: String(localized: "This trip is cancelled"), note: note)
        }
    }

    @ViewBuilder
    private func map(_ detail: EventDetail) -> some View {
        if let location = detail.location {
            EventMapSection(location: location, image: viewModel.mapImage) { size in
                if size != mapSize {
                    mapSize = size
                }
            }
        }
    }

    @ViewBuilder
    private func why(_ detail: EventDetail) -> some View {
        if !detail.summary.isEmpty || !detail.background.isEmpty {
            EventWhySection(quote: detail.summary, background: detail.background)
        }
    }

    @ViewBuilder
    private func covers(_ detail: EventDetail) -> some View {
        if !detail.covers.isEmpty {
            EventCoversSection(
                title: detail.event.fee.map { "What \($0.formatted) covers" } ?? "What's included",
                covers: detail.covers,
                fitsGrid: detail.coversFitGrid,
                notCovered: detail.notCovered
            )
        }
    }

    @ViewBuilder
    private func roles(_ detail: EventDetail) -> some View {
        if !detail.roles.isEmpty {
            EventRolesSection(roles: detail.roles)
        }
    }

    @ViewBuilder
    private func bring(_ detail: EventDetail) -> some View {
        if !detail.bringList.isEmpty {
            EventBringSection(items: detail.bringList)
        }
    }
}

// MARK: - Previews: one per state

@MainActor
private func previewViewModel(
    id: String = "behia",
    _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse = SampleStub.handle
) -> EventDetailViewModel {
    EventDetailViewModel(
        api: EventsAPI(client: StubHTTPClient(handler)),
        eventID: id,
        imageLoader: URLSessionImageLoader(),
        snapshotter: AppleMapSnapshotter()
    )
}

#Preview("Guest") {
    EventDetailView(viewModel: previewViewModel()).theme(.crossdrive)
}

#Preview("Going") {
    EventDetailView(viewModel: previewViewModel(id: "behia-going")).theme(.crossdrive)
}

#Preview("Pending") {
    EventDetailView(viewModel: previewViewModel(id: "behia-pending")).theme(.crossdrive)
}

#Preview("Cancelled") {
    EventDetailView(viewModel: previewViewModel(id: "sorsogon")).theme(.crossdrive)
}

#Preview("Full") {
    EventDetailView(viewModel: previewViewModel(id: "behia-full")).theme(.crossdrive)
}

#Preview("Mainland") {
    EventDetailView(viewModel: previewViewModel(id: "bulan")).theme(.crossdrive)
}

#Preview("Loading") {
    EventDetailView(
        viewModel: previewViewModel { _ in
            try await Task.sleep(for: .seconds(3600))
            return .json("{}")
        }
    )
    .theme(.crossdrive)
}

#Preview("Not available") {
    EventDetailView(viewModel: previewViewModel { _ in .json("{}", status: 404) })
        .theme(.crossdrive)
}

#Preview("Error") {
    EventDetailView(viewModel: previewViewModel { _ in .json("{}", status: 500) })
        .theme(.crossdrive)
}

#Preview("Offline") {
    EventDetailView(viewModel: previewViewModel { _ in throw NetworkError.noConnection })
        .theme(.crossdrive)
}

/// Where a trip was opened from, so its back control and its "not available"
/// action name the place they return to.
enum EventDetailSource {
    case events
    case home
    /// A story's next-trip card.
    case story

    var backLabel: LocalizedStringKey {
        switch self {
        case .events: "Back to Events"
        case .home: "Back to Home"
        case .story: "Back to the story"
        }
    }

    var unavailableActionTitle: String {
        switch self {
        case .events: "See events"
        case .home, .story: "Go back"
        }
    }
}

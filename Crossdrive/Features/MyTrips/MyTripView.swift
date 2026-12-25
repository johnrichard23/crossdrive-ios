import DataLayer
import DesignSystem
import SwiftUI

/// One joined trip: where you stand, what is left to do, where and when to
/// meet, and what is next. Opens from the saved copy when there is no signal.
struct MyTripView: View {
    @State private var viewModel: MyTripViewModel
    private let eventsAPI: EventsAPI
    private let imageLoader: any ImageLoading
    /// Off where the stack can't open a story.
    private let showsStoryLink: Bool
    /// "See other trips" stays hidden until this is set.
    private let onSeeOtherTrips: (() -> Void)?

    @Environment(\.theme) private var theme
    @Environment(\.isOnline) private var isOnline
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var ringSize: CGFloat = 14
    /// Pay was picked in the to-do sheet: push it once the sheet has gone,
    /// since a push made while a sheet is closing can be dropped.
    @State private var paysAfterSheet = false
    @State private var showsPay = false

    init(
        viewModel: MyTripViewModel,
        eventsAPI: EventsAPI,
        imageLoader: any ImageLoading,
        showsStoryLink: Bool = true,
        onSeeOtherTrips: (() -> Void)? = nil
    ) {
        _viewModel = State(initialValue: viewModel)
        self.showsStoryLink = showsStoryLink
        self.onSeeOtherTrips = onSeeOtherTrips
        self.eventsAPI = eventsAPI
        self.imageLoader = imageLoader
    }

    var body: some View {
        content
            .background(theme.background)
            .navigationTitle(viewModel.state.value?.event.name ?? "")
            .navigationBarTitleDisplayMode(.inline)
            .dsToast($viewModel.toast)
            .task { await viewModel.load() }
            .onAppear { viewModel.isOnline = isOnline }
            .onChange(of: isOnline) { _, isOnline in
                viewModel.isOnline = isOnline
                if isOnline {
                    Task { await viewModel.connectionRestored() }
                }
            }
            // The floating tab bar would sit over the panel's foot.
            .toolbar(viewModel.isShowingToDos ? .hidden : .automatic, for: .tabBar)
            // The bar is drawn above the dim: no Back (or edge swipe) out from under the panel.
            .navigationBarBackButtonHidden(viewModel.isShowingToDos)
            .bottomPanel(isPresented: $viewModel.isShowingToDos, onDismiss: {
                if paysAfterSheet {
                    paysAfterSheet = false
                    showsPay = true
                }
            }, content: {
                if let trip = viewModel.state.value {
                    MyTripToDoSheet(
                        trip: trip,
                        onPay: {
                            paysAfterSheet = true
                            viewModel.isShowingToDos = false
                        },
                        onClose: { viewModel.isShowingToDos = false }
                    )
                }
            })
            // After the panel, so it hides the to-do list too.
            .privacyCover()
            .navigationDestination(isPresented: $showsPay) {
                if let trip = viewModel.state.value {
                    MyTripPayLoader(
                        trip: trip,
                        eventsAPI: eventsAPI,
                        imageLoader: imageLoader,
                        onDone: {
                            showsPay = false
                            Task { await viewModel.load(forceReload: true) }
                        }
                    )
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            MyTripSkeleton()
        case let .loaded(trip):
            loaded(trip)
        case .failed:
            DSStateView.error(
                message: "Check your connection, then try again.",
                title: "Couldn't load your trip"
            ) {
                Task { await viewModel.load() }
            }
        case .offline:
            DSStateView.offline { Task { await viewModel.load() } }
        }
    }

    private func loaded(_ trip: MyTrip) -> some View {
        // `mode` reads the clock: a trip that ends while open turns into "You went".
        TimelineView(.everyMinute) { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    switch viewModel.mode {
                    case .active:
                        active(trip)
                    case let .cancelled(note):
                        MyTripCancelledSection(note: note, onSeeOtherTrips: onSeeOtherTrips)
                    case .went:
                        MyTripWentSection(
                            trip: trip,
                            showsStoryLink: showsStoryLink,
                            onSeeOtherTrips: onSeeOtherTrips
                        )
                    }
                }
                .screenMargins()
                .padding(.top, 8)
                .padding(.bottom, theme.spacing.groupGap)
            }
        }
        .refreshable { await viewModel.load(forceReload: true) }
        .offlineNote(Text(viewModel.offlineMessage))
    }

    // MARK: - Pieces

    @ViewBuilder private func active(_ trip: MyTrip) -> some View {
        header(trip)
        if !trip.toDos.isEmpty {
            toDoBanner(trip.toDos)
        }
        tabPicker
        switch viewModel.tab {
        case .trip:
            tripTab(trip)
        case .packing:
            MyTripPackingTab(
                trip: trip,
                isOnline: isOnline,
                reminderNeedsSettings: viewModel.reminderNeedsSettings,
                onToggle: { item in Task { await viewModel.toggle(item) } },
                onReminder: { isOn in Task { await viewModel.setReminder(isOn) } }
            )
        }
    }

    @ViewBuilder private func tripTab(_ trip: MyTrip) -> some View {
        if let meetup = trip.meetup {
            MyTripMeetCard(meetup: meetup, lead: trip.lead)
        }
        savedLine
        upNext(viewModel.upNext, tripID: trip.id)
    }

    /// Trip | Packing; a menu at the largest text sizes, where two segments don't fit.
    @ViewBuilder private var tabPicker: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Menu {
                Picker("My trip sections", selection: $viewModel.tab) {
                    ForEach(MyTripViewModel.Tab.allCases, id: \.self) { tab in
                        Text(tab.title).tag(tab)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(viewModel.tab.title)
                    DSIcon(.system("chevron.down"), role: .subheadline)
                }
                .textRole(.body, emphasized: true)
                .foregroundStyle(theme.labelPrimary)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(theme.surfacePressed, in: Capsule())
            }
        } else {
            DSSegmentedControl(
                selection: $viewModel.tab,
                options: MyTripViewModel.Tab.allCases,
                title: \.title
            )
        }
    }

    private func header(_ trip: MyTrip) -> some View {
        CDFlowLayout(spacing: 10) {
            statusPill(trip.status)
            if let countdown = viewModel.countdown {
                Text(countdown)
                    .textRole(.subheadline)
                    .foregroundStyle(theme.labelSecondary)
            }
        }
    }

    private func statusPill(_ status: MyTrip.Status) -> some View {
        MyTripStatusTag(status: status)
    }

    private func toDoBanner(_ toDos: [MyTrip.ToDo]) -> some View {
        Button { viewModel.isShowingToDos = true } label: {
            HStack(spacing: 10) {
                // At the largest sizes the words need the width more than the icon does.
                if !dynamicTypeSize.isAccessibilitySize {
                    DSIcon(.system("checklist"), role: .title3)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(Self.bannerTitle(count: toDos.count))
                        .textRole(.subheadline, emphasized: true)
                    Text(Self.bannerDetail(toDos))
                        .textRole(.footnote)
                }
                Spacer(minLength: 0)
                DSIcon(.chevronRight, role: .subheadline)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(CDColor.onHarvestSoft)
            .padding(.leading, 14)
            .padding(.trailing, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 52)
            .background(CDColor.harvestSoft, in: DesignSystem.Radius.shape(12))
            .contentShape(DesignSystem.Radius.shape(12))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var savedLine: some View {
        Label {
            Text("Saved on this phone, so it opens with no signal")
        } icon: {
            DSIcon(.download, role: .footnote)
        }
        .textRole(.footnote)
        .foregroundStyle(theme.labelSecondary)
    }

    /// The heading and the schedule link show for every joined trip; the next
    /// activity only once the person is confirmed and the schedule is out.
    private func upNext(_ item: MyTrip.ScheduleItem?, tripID: Event.ID) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    upNextHeading
                    Spacer(minLength: 8)
                    // The 44-pt tap area overhangs the heading's line instead of pushing it down.
                    scheduleLink(tripID).padding(.vertical, -10)
                }
                VStack(alignment: .leading, spacing: 4) {
                    upNextHeading
                    scheduleLink(tripID)
                }
            }
            if let item {
                upNextItem(item)
            }
        }
        .padding(.top, 4)
    }

    private var upNextHeading: some View {
        Text("Up next")
            .textRole(.title3, emphasized: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func scheduleLink(_ tripID: Event.ID) -> some View {
        NavigationLink(value: EventsRoute.schedule(tripID)) {
            Text("See the full schedule")
                .textRole(.subheadline, emphasized: true)
                .foregroundStyle(theme.accent)
                .frame(minHeight: DesignSystem.minTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func upNextItem(_ item: MyTrip.ScheduleItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .strokeBorder(theme.accent, lineWidth: 2)
                .frame(width: ringSize, height: ringSize)
                .padding(.top, 3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(MyTrip.time.format(item.startsAt))
                    .textRole(.body, emphasized: true)
                Text(item.title)
                    .textRole(.body)
                    .foregroundStyle(theme.labelSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// "2 things to do before you go".
    static func bannerTitle(count: Int) -> String {
        count == 1
            ? String(localized: "1 thing to do before you go")
            : String(localized: "\(count) things to do before you go")
    }

    /// "Trip fee".
    static func bannerDetail(_ toDos: [MyTrip.ToDo]) -> String {
        let names = toDos.map(\.shortName)
        let text = ListFormatter.localizedString(byJoining: names)
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

// MARK: - Previews

@MainActor
private func myTripPreview(
    _ id: Event.ID,
    _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
) -> some View {
    let container = DependencyContainer.preview(client: StubHTTPClient(handler))
    return NavigationStack {
        MyTripView(
            viewModel: MyTripViewModel(tripID: id, container: container),
            eventsAPI: container.eventsAPI,
            imageLoader: container.imageLoader,
            onSeeOtherTrips: {}
        )
    }
    .theme(.crossdrive)
}

#Preview("Going") { myTripPreview("behia-going", SampleStub.handle) }
#Preview("Pending") { myTripPreview("camp-feb", SampleStub.handle) }
#Preview("Waitlisted") { myTripPreview("bulan", SampleStub.handle) }
#Preview("Cancelled") { myTripPreview("sorsogon", SampleStub.handle) }
#Preview("You went") { myTripPreview("behia-2025", SampleStub.handle) }
#Preview("Loading") {
    myTripPreview("behia-going") { _ in
        try await Task.sleep(for: .seconds(3600))
        return .json("[]")
    }
}

#Preview("Offline") { myTripPreview("behia-going") { _ in throw NetworkError.noConnection } }

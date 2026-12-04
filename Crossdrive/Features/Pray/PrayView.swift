import DataLayer
import DesignSystem
import SwiftUI

/// Pray: today's item, the people group of the day, the prayer requests and a
/// verse. A guest who taps "I prayed" is asked to sign in first.
struct PrayView: View {
    @State private var viewModel: PrayViewModel
    @Binding private var path: [PrayRoute]

    @Environment(\.theme) private var theme
    @Environment(\.isOnline) private var isOnline
    @Environment(\.accountGate) private var accountGate
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var sizeClass

    init(viewModel: PrayViewModel, path: Binding<[PrayRoute]>) {
        _viewModel = State(initialValue: viewModel)
        _path = path
    }

    var body: some View {
        NavigationStack(path: $path) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pray")
                    .textRole(.largeTitle, emphasized: true)
                    .accessibilityAddTraits(.isHeader)
                    .screenMargins()
                    .padding(.top, 8)
                content
            }
            .background(theme.background)
            .navigationTitle("Pray")
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: PrayRoute.self) { route in
                switch route {
                case let .request(id):
                    PrayerRequestView(viewModel: viewModel, id: id, pray: pray)
                case .nation:
                    NationDetailView(viewModel: viewModel, pray: pray)
                }
            }
        }
        .dsToast($viewModel.toast)
        .task { await viewModel.load() }
        .onAppear { viewModel.isOnline = isOnline }
        .onChange(of: isOnline) { _, isOnline in
            viewModel.isOnline = isOnline
            if isOnline {
                Task { await viewModel.connectionRestored() }
            }
        }
    }

    /// Every "I prayed" goes through here, so a guest always meets sign-in first.
    private func pray(_ id: HomePrayer.ID) {
        accountGate { Task { await viewModel.pray(id) } }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            ScrollView { PraySkeleton() }
                .scrollDisabled(true)
        case let .loaded(feed) where feed.isEmpty:
            DSStateView(
                "No prayer items yet.",
                message: "The CrossDrive team posts what to pray for here. Check back soon.",
                systemImage: "heart"
            )
            .offlineNote()
        case let .loaded(feed):
            list(feed).offlineNote()
        case .failed:
            DSStateView.error(
                message: "Check your connection, then try again.",
                title: "Couldn't load prayer items"
            ) {
                Task { await viewModel.load() }
            }
        case .offline:
            DSStateView.offline { Task { await viewModel.load() } }
        }
    }

    private func list(_ feed: PrayFeed) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let today = feed.today {
                    section("Today") {
                        PrayTodayCard(item: today, hasPrayed: viewModel.hasPrayed(today.id)) {
                            pray(today.id)
                        }
                        .screenMargins()
                    }
                }
                if let nation = feed.nation {
                    section(
                        "Pray for the nations",
                        subtitle: "A people group with few followers of Jesus."
                    ) {
                        PrayNationCard(
                            nation: nation,
                            hasPrayed: viewModel.hasPrayed(nation.prayer.id)
                        ) {
                            pray(nation.prayer.id)
                        }
                        .screenMargins()
                    }
                }
                if !feed.requests.isEmpty {
                    section("Prayer requests", subtitle: "From the CrossDrive team.") {
                        requestsRow(feed.requests)
                    }
                }
            }
            .padding(.bottom, theme.spacing.groupGap)
        }
        .refreshable { await viewModel.load(forceReload: true) }
    }

    /// Requests side by side, each most of the screen wide, snapping to the margin.
    private func requestsRow(_ requests: [PrayerItem]) -> some View {
        let share: CGFloat = dynamicTypeSize.isAccessibilitySize ? 0.88 : 0.8
        return ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(requests) { item in
                    PrayRequestCard(item: item, hasPrayed: viewModel.hasPrayed(item.id)) {
                        pray(item.id)
                    }
                    .containerRelativeFrame(.horizontal) { width, _ in width * share }
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(
            .horizontal,
            theme.spacing.screenMargin(for: sizeClass),
            for: .scrollContent
        )
    }

    /// A heading like the Ministries tab's: the title, an optional line under it,
    /// then the section.
    private func section(
        _ title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .textRole(.title2, emphasized: true)
                    .foregroundStyle(theme.labelPrimary)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle {
                    Text(subtitle)
                        .textRole(.subheadline)
                        .foregroundStyle(theme.labelSecondary)
                }
            }
            .screenMargins()
            content()
        }
        .padding(.top, 12)
    }
}

/// Grey blocks shaped like the page: a title and today's card, a title and the
/// people group card, then a title and the requests row with the next card peeking in.
struct PraySkeleton: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            title.screenMargins().padding(.top, 12)
            card(lines: [0.7, 0.4], button: true).screenMargins()
            title.screenMargins().padding(.top, 12)
            card(lines: [0.5, 0.8], button: true).screenMargins()
            title.screenMargins().padding(.top, 12)
            GeometryReader { proxy in
                HStack(spacing: 12) {
                    card(lines: [1, 0.6], button: true).frame(width: proxy.size.width * 0.8)
                    card(lines: [1, 0.6], button: true).frame(width: proxy.size.width * 0.8)
                }
                .padding(.leading, theme.spacing.screenMarginCompact)
            }
            .frame(height: 150)
        }
        .dsLoading(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }

    private var title: some View {
        DesignSystem.Radius.shape(8)
            .fill(theme.surfacePressed)
            .frame(width: 190, height: 26)
    }

    private func card(lines: [CGFloat], button: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(lines.indices, id: \.self) { index in
                GeometryReader { proxy in
                    DesignSystem.Radius.shape(8)
                        .fill(theme.surfacePressed)
                        .frame(width: proxy.size.width * lines[index])
                }
                .frame(height: 18)
            }
            if button {
                Capsule().fill(theme.surfacePressed).frame(width: 110, height: 40)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: DesignSystem.Radius.shape(20))
        .overlay(DesignSystem.Radius.shape(20).stroke(theme.separator, lineWidth: 1))
    }
}

// MARK: - Previews: one per state

@MainActor
private func previewScreen(
    _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse
) -> some View {
    PrayView(
        viewModel: PrayViewModel(api: PrayerAPI(client: StubHTTPClient(handler))),
        path: .constant([])
    )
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
    previewScreen { _ in .json(#"{"requests": []}"#) }
}

#Preview("Error") {
    previewScreen { _ in .json("{}", status: 500) }
}

#Preview("Offline") {
    previewScreen { _ in throw NetworkError.noConnection }
}

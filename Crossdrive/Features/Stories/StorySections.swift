import DesignSystem
import SwiftUI

/// The top of a story: the photo with the title and byline on it, over a dark
/// fade. Shaped like `EventHero`, but grows when large text needs the room.
struct StoryHero: View {
    static let height: CGFloat = 430
    /// How far the page's rounded top covers the photo's bottom edge.
    static let sheetRadius: CGFloat = 36

    let story: Story
    /// Loaded with the page when it came in time, else the remote one shows.
    let image: UIImage?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Room kept above the title for the back button, which grows with the text.
    static func titleInset(isAccessibilitySize: Bool) -> CGFloat {
        isAccessibilitySize ? 170 : 110
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let kind = story.kind {
                StoryKindTag(kind: kind, onDark: true)
                    .padding(.bottom, 4)
            }
            Text(story.title)
                .csDisplay(size: 34, lineHeight: 38, tracking: -0.68)
                .foregroundStyle(CDColor.onPine)
                .accessibilityAddTraits(.isHeader)
            if let byline = story.byline {
                Text(byline)
                    .textRole(.subheadline)
                    .foregroundStyle(CDColor.onScrimMuted)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .screenMargins()
        .padding(.top, Self.titleInset(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize))
        .padding(.bottom, 18 + Self.sheetRadius)
        .background {
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: CDColor.pineGround.opacity(0.72), location: 0.55),
                    .init(color: CDColor.pineGround.opacity(0.94), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(minHeight: Self.height, alignment: .bottom)
        .background { photo.accessibilityHidden(true) }
    }

    /// An overlay on the Pine ground, so a filled photo never widens the page.
    private var photo: some View {
        CDColor.pineGround
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    DSRemoteImage(url: story.coverURL) { DSImagePlaceholder() }
                }
            }
            .clipped()
    }
}

/// The story's text: the first paragraph, then the rest behind "Read more".
struct StoryBody: View {
    let paragraphs: [String]

    @State private var isExpanded = false

    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static func visible(_ paragraphs: [String], expanded: Bool) -> [String] {
        expanded ? paragraphs : Array(paragraphs.prefix(1))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            let shown = Self.visible(paragraphs, expanded: isExpanded)
            ForEach(Array(shown.enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph)
                    .textRole(.body)
                    .foregroundStyle(theme.labelPrimary)
            }
            if paragraphs.count > 1 {
                Button {
                    withAnimation(reduceMotion ? nil : DesignSystem.Motion.enter) {
                        isExpanded.toggle()
                    }
                } label: {
                    if isExpanded {
                        Text("Show less")
                    } else {
                        Text("Read more")
                    }
                }
                .buttonStyle(.ds(.outline, size: .regular))
            }
        }
        .padding(.top, 4)
    }
}

/// The pull quote: the line, and where it comes from.
struct StoryQuote: View {
    let quote: String
    let caption: String?

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(quote)
                .csDisplay(size: 28, lineHeight: 34)
                .foregroundStyle(theme.labelPrimary)
            if let caption {
                Text(caption)
                    .textRole(.footnote)
                    .foregroundStyle(theme.labelSecondary)
            }
        }
        .padding(.top, 6)
        .accessibilityElement(children: .combine)
    }
}

/// "Watch the film" on a dark card; opens in Safari, so it needs a connection.
struct StoryFilmCard: View {
    let credit: String?
    let isOnline: Bool
    let onWatch: () -> Void

    var body: some View {
        Button(action: onWatch) {
            HStack(spacing: 14) {
                Image(systemName: "play.fill")
                    .foregroundStyle(CDColor.pineGround)
                    .frame(width: 48, height: 48)
                    .background(CDColor.accentOnPine, in: Circle())
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .opacity(isOnline ? 1 : 0.55)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Watch the film")
                        .textRole(.headline)
                        .foregroundStyle(CDColor.onPine)
                        .opacity(isOnline ? 1 : 0.55)
                    Text(detail)
                        .textRole(.footnote)
                        .foregroundStyle(CDColor.onPineMuted)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(CDColor.pineGround, in: DesignSystem.Radius.shape(20))
        }
        // Offline only the icon and title fade; the reason stays readable.
        .buttonStyle(.undimmed)
        .disabled(!isOnline)
        .padding(.top, 6)
    }

    private var detail: String {
        guard isOnline else { return String(localized: "Needs a connection.") }
        if let credit {
            return String(localized: "\(credit.asSentence) Opens in Safari.")
        }
        return String(localized: "Opens in Safari.")
    }
}

/// Which photo of the story the viewer opens on.
struct PhotoSelection: Identifiable {
    let index: Int
    var id: Int {
        index
    }
}

/// The story's photos as a three-column grid under a "Photos" heading. With
/// more than six, the sixth tile shows how many more there are.
struct StoryPhotoGrid: View {
    let photos: [StoryMedia]
    let onOpen: (Int) -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let spacing: CGFloat = 4

    /// One photo is already the hero, so the section needs at least two.
    static func shows(photoCount: Int) -> Bool {
        photoCount > 1
    }

    /// How many photo tiles show, and how many more the last tile counts.
    static func tiles(photoCount: Int) -> (photos: Int, more: Int) {
        photoCount > 6 ? (5, photoCount - 5) : (photoCount, 0)
    }

    var body: some View {
        let tiles = Self.tiles(photoCount: photos.count)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Photos")
                    .textRole(.title3, emphasized: true)
                    .foregroundStyle(theme.labelPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(photos.count, format: .number)
                    .textRole(.subheadline)
                    .foregroundStyle(theme.labelSecondary)
            }
            LazyVGrid(columns: columns, spacing: Self.spacing) {
                ForEach(0 ..< tiles.photos, id: \.self) { index in
                    tile(index)
                }
                if tiles.more > 0 {
                    moreTile(tiles.more, opens: tiles.photos)
                }
            }
        }
        .padding(.top, 20)
    }

    /// Two columns at accessibility sizes, so the tiles stay worth tapping.
    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 2 : 3
        return Array(repeating: GridItem(.flexible(), spacing: Self.spacing), count: count)
    }

    private func tile(_ index: Int) -> some View {
        Button { onOpen(index) } label: {
            theme.surfacePressed
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    DSRemoteImage(
                        url: photos[index].url,
                        accessibilityLabel: photos[index].caption
                            ?? String(localized: "Photo \(index + 1) of \(photos.count)")
                    ) { DSImagePlaceholder() }
                }
                .clipShape(DesignSystem.Radius.shape(8))
        }
        .buttonStyle(.plain)
    }

    private func moreTile(_ count: Int, opens index: Int) -> some View {
        Button { onOpen(index) } label: {
            theme.surfacePressed
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    Text("+\(count)")
                        .textRole(.title3, emphasized: true)
                        .foregroundStyle(theme.labelPrimary)
                }
                .clipShape(DesignSystem.Radius.shape(8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("See \(count) more photos"))
    }
}

/// The next trip to the same place, as a row that opens its detail.
struct StoryNextTripCard: View {
    let trip: Event

    @Environment(\.theme) private var theme

    var body: some View {
        NavigationLink(value: EventsRoute.detail(trip.id)) {
            HStack(spacing: 12) {
                DSRemoteImage(url: trip.heroImageURL) { DSImagePlaceholder() }
                    .frame(width: 56, height: 56)
                    .clipShape(DesignSystem.Radius.shape(10))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Next mission trip")
                        .textRole(.footnote)
                        .foregroundStyle(theme.labelSecondary)
                    Text("\(trip.title) · \(trip.dateRangeLabel)")
                        .textRole(.callout, emphasized: true)
                        .foregroundStyle(theme.labelPrimary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                DSIcon(.chevronRight, role: .body)
                    .foregroundStyle(theme.labelTertiary)
                    .accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(theme.surface, in: DesignSystem.Radius.shape(16))
            .overlay(DesignSystem.Radius.shape(16).stroke(theme.separator, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 14)
    }
}

/// Grey blocks shaped like the page: the photo with the title and byline on
/// it, then a few lines of text.
struct StorySkeleton: View {
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Rectangle()
                    .fill(theme.surfacePressed)
                    .frame(height: StoryHero.height)
                    .overlay(alignment: .bottomLeading) {
                        VStack(alignment: .leading, spacing: 10) {
                            block(width: 260, height: 34, radius: 8, fill: theme.surface)
                            block(width: 220, height: 14, radius: 6, fill: theme.surface)
                        }
                        .screenMargins()
                        .padding(.bottom, 18 + StoryHero.sheetRadius)
                    }
                VStack(alignment: .leading, spacing: 14) {
                    block(height: 17, radius: 6)
                    block(height: 17, radius: 6)
                    block(width: 240, height: 17, radius: 6)
                    block(height: 44, radius: 22).padding(.top, 4)
                    block(height: 76, radius: 20).padding(.top, 6)
                    HStack(spacing: 4) {
                        ForEach(0 ..< 3, id: \.self) { _ in
                            theme.surfacePressed
                                .aspectRatio(1, contentMode: .fit)
                                .clipShape(DesignSystem.Radius.shape(8))
                        }
                    }
                    .padding(.top, 6)
                }
                .screenMargins()
                .padding(.top, 24)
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
            .dsLoading(true)
        }
        .scrollDisabled(true)
        .ignoresSafeArea(edges: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }

    private func block(
        width: CGFloat? = nil,
        height: CGFloat,
        radius: CGFloat,
        fill: Color? = nil
    ) -> some View {
        DesignSystem.Radius.shape(radius)
            .fill(fill ?? theme.surfacePressed)
            .frame(maxWidth: width ?? .infinity, alignment: .leading)
            .frame(width: width, height: height)
    }
}

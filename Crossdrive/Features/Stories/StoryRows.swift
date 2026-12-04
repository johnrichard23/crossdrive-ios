import DesignSystem
import SwiftUI

extension Story {
    /// The words after the kind on the first card ("Video", "4 photos").
    var markLabel: String? {
        switch mark {
        case .none: nil
        case .video: String(localized: "Video")
        case let .photos(count): String(localized: "\(count) photos")
        }
    }

    /// The grey line under a row's title: what it is, then the summary.
    /// A film that opens straight in Safari says so, or that it needs a
    /// connection when there is none.
    func rowDetail(isOnline: Bool) -> String {
        // A story with no summary drops it and its separator.
        switch (mark, opening) {
        case (.video, .film) where !isOnline:
            String(localized: "Video · Needs a connection.")
        case (.video, .film) where summary.isEmpty:
            String(localized: "Video · Opens in Safari.")
        case (.video, .film):
            String(localized: "Video · \(summary.asSentence) Opens in Safari.")
        case (.video, _) where summary.isEmpty:
            String(localized: "Video")
        case (.video, _):
            String(localized: "Video · \(summary)")
        case let (.photos(count), _) where summary.isEmpty:
            String(localized: "\(count) photos")
        case let (.photos(count), _):
            String(localized: "\(count) photos · \(summary)")
        case (.none, _):
            summary
        }
    }

    /// A film that opens straight in Safari can't open offline.
    func isDimmed(isOnline: Bool) -> Bool {
        if case .film = opening {
            !isOnline
        } else {
            false
        }
    }
}

extension String {
    /// Ends the text with a full stop, unless it already ends a sentence.
    var asSentence: String {
        guard let last, !".!?".contains(last) else { return self }
        return self + "."
    }
}

/// A button that leaves dimming to its label, so a disabled one isn't dimmed
/// twice.
struct UndimmedButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.7 : 1)
    }
}

extension ButtonStyle where Self == UndimmedButtonStyle {
    static var undimmed: UndimmedButtonStyle {
        UndimmedButtonStyle()
    }
}

/// The story's kind as a pill: a trip in soft purple, a camp outlined, a
/// conference in solid dark.
struct StoryKindTag: View {
    let kind: Story.Kind

    @Environment(\.theme) private var theme

    var body: some View {
        switch kind {
        case .trip:
            Text(kind.tagLabel)
                .textRole(.footnote, emphasized: true)
                .foregroundStyle(CDColor.onBrandSoft)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(CDColor.brandSoft, in: Capsule())
        case .camp:
            Text(kind.tagLabel)
                .textRole(.footnote, emphasized: true)
                .foregroundStyle(theme.labelPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 2)
                .overlay(Capsule().stroke(theme.labelPrimary, lineWidth: 1.5))
        case .conference:
            Text(kind.tagLabel)
                .textRole(.footnote, emphasized: true)
                .foregroundStyle(theme.background)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(theme.labelPrimary, in: Capsule())
        }
    }
}

/// The newest story, large: its photo, its kind and mark, title and summary.
struct StoryFeatureCard: View {
    static let photoHeight: CGFloat = 150

    let story: Story
    /// Ready before the list shows; the remote image is the fallback.
    let photo: UIImage?
    var isOnline = true

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isDimmed = story.isDimmed(isOnline: isOnline)
        VStack(alignment: .leading, spacing: 10) {
            // Faded like an offline row; the reason below stays readable.
            VStack(alignment: .leading, spacing: 10) {
                picture
                kindLayout {
                    if let kind = story.kind {
                        StoryKindTag(kind: kind)
                    }
                    if let markLabel = story.markLabel {
                        // The dot only joins them while both share a line.
                        Text(verbatim: isStacked ? markLabel : "· \(markLabel)")
                            .textRole(.subheadline)
                            .foregroundStyle(theme.labelSecondary)
                    }
                }
                Text(story.title)
                    .csDisplay(size: 26, lineHeight: 31, tracking: -0.26)
                    .foregroundStyle(theme.labelPrimary)
                Text(story.summary)
                    .textRole(.callout)
                    .foregroundStyle(theme.labelSecondary)
            }
            .opacity(isDimmed ? 0.55 : 1)
            // A film alone opens in Safari, so offline the card says why it can't open.
            if isDimmed {
                Text("Needs a connection.")
                    .textRole(.subheadline, emphasized: true)
                    .foregroundStyle(theme.labelSecondary)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 14)
        .accessibilityElement(children: .combine)
    }

    private var isStacked: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    /// The kind and the mark, stacked at accessibility sizes so neither wraps.
    private var kindLayout: AnyLayout {
        isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 8))
    }

    private var picture: some View {
        theme.surfacePressed
            .frame(height: Self.photoHeight)
            .overlay {
                if let photo {
                    Image(uiImage: photo).resizable().scaledToFill()
                } else {
                    DSRemoteImage(url: story.coverURL) { DSImagePlaceholder() }
                }
            }
            .overlay {
                if story.mark == .video {
                    Image(systemName: "play.fill")
                        .font(.title2)
                        // The circle is white in both modes, so the icon stays dark.
                        .foregroundStyle(CDColor.onHarvest)
                        .frame(width: 56, height: 56)
                        .background(.white.opacity(0.94), in: Circle())
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
            }
            .clipShape(DesignSystem.Radius.shape(20))
    }
}

/// One story under the first: a square picture, then its title and what it is.
struct StoryRow: View {
    static let thumbnailSize: CGFloat = 72

    let story: Story
    let isOnline: Bool

    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 14) {
            thumbnail
            VStack(alignment: .leading, spacing: 4) {
                if story.mark == .none, let kind = story.kind {
                    StoryKindTag(kind: kind)
                }
                Text(story.title)
                    .textRole(.headline)
                    .foregroundStyle(theme.labelPrimary)
                Text(story.rowDetail(isOnline: isOnline))
                    .textRole(.subheadline)
                    .foregroundStyle(theme.labelSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .multilineTextAlignment(.leading)
        .padding(.vertical, 14)
        .overlay(alignment: .top) { theme.separator.frame(height: 1) }
        .opacity(story.isDimmed(isOnline: isOnline) ? 0.55 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var thumbnail: some View {
        switch story.mark {
        case .video:
            remote(story.coverURL)
                .overlay { CDColor.pineGround.opacity(0.38) }
                .overlay {
                    Image(systemName: "play.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                }
                .clipShape(DesignSystem.Radius.shape(12))
        case let .photos(count) where Self.usesGrid(photoCount: count):
            photoGrid(count: count)
        case let .photos(count):
            remote(story.coverURL)
                .clipShape(DesignSystem.Radius.shape(12))
                .overlay(alignment: .bottomTrailing) { countBadge(count) }
        case .none:
            remote(story.coverURL).clipShape(DesignSystem.Radius.shape(12))
        }
    }

    private func remote(_ url: URL?) -> some View {
        DSRemoteImage(url: url) { DSImagePlaceholder() }
            .frame(width: Self.thumbnailSize, height: Self.thumbnailSize)
    }

    /// The first four photos in a two-by-two square, with the count on top.
    private func photoGrid(count: Int) -> some View {
        let photos = Array(story.photos.prefix(4))
        let side = (Self.thumbnailSize - 3) / 2
        return Grid(horizontalSpacing: 3, verticalSpacing: 3) {
            ForEach(0 ..< 2, id: \.self) { row in
                GridRow {
                    ForEach(0 ..< 2, id: \.self) { column in
                        let index = row * 2 + column
                        let url = photos.indices.contains(index) ? photos[index].url : nil
                        DSRemoteImage(url: url) { DSImagePlaceholder() }
                            .frame(width: side, height: side)
                            .clipShape(Self.tile(row: row, column: column))
                    }
                }
            }
        }
        .overlay(alignment: .bottomTrailing) { countBadge(count) }
    }

    /// The grid needs four photos; with fewer, empty squares would look broken.
    static func usesGrid(photoCount: Int) -> Bool {
        photoCount >= 4
    }

    private func countBadge(_ count: Int) -> some View {
        Text(count, format: .number)
            .textRole(.caption1, emphasized: true)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 1)
            .background(CDColor.pineGround, in: Capsule())
            .padding(4)
            // Larger would cover the photos; the row's text says the count too.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    /// Round on the square's outer corner only.
    private static func tile(row: Int, column: Int) -> UnevenRoundedRectangle {
        let outer: CGFloat = 18
        let inner: CGFloat = 2
        return UnevenRoundedRectangle(
            topLeadingRadius: row == 0 && column == 0 ? outer : inner,
            bottomLeadingRadius: row == 1 && column == 0 ? outer : inner,
            bottomTrailingRadius: row == 1 && column == 1 ? outer : inner,
            topTrailingRadius: row == 0 && column == 1 ? outer : inner,
            style: .continuous
        )
    }
}

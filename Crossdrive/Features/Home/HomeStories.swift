import DesignSystem
import SwiftUI

/// "Mission stories": the latest as one large card, then up to three before
/// it as tiles. Each opens its story page. Shown when either is there, so
/// "See all" stays reachable when the latest story is left out.
struct HomeStories: View {
    nonisolated static let tileHeight: CGFloat = 84

    let story: HomeStory?
    var earlier: [HomeStory] = []
    let photo: UIImage?
    /// Tile photos ready before Home shows; the remote image is the fallback.
    var tilePhotos: [URL: UIImage] = [:]
    let height: CGFloat
    let onOpen: (HomeStory.ID) -> Void
    var onSeeAll: () -> Void = {}

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                Text("Mission stories")
                    .textRole(.title3, emphasized: true)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity, alignment: .leading)
                // The frame is inside the label, so the whole 44 pt answers a tap.
                Button(action: onSeeAll) {
                    Text("See all")
                        .textRole(.subheadline, emphasized: true)
                        .foregroundStyle(theme.accent)
                        .frame(minHeight: DesignSystem.minTapTarget, alignment: .bottom)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("See all stories"))
            }
            if let story {
                card(story).padding(.top, 14)
            }
            if !earlier.isEmpty {
                tiles.padding(.top, 14)
            }
        }
    }

    /// Side by side; stacked at accessibility sizes, where three would not fit.
    private var tiles: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        return layout {
            ForEach(earlier) { story in
                Button { onOpen(story.id) } label: { tile(story) }
                    .buttonStyle(.plain)
            }
        }
    }

    private func tile(_ story: HomeStory) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            theme.surfacePressed
                .frame(height: Self.tileHeight)
                .overlay {
                    if let ready = story.imageURL.flatMap({ tilePhotos[$0] }) {
                        Image(uiImage: ready).resizable().scaledToFill()
                    } else {
                        DSRemoteImage(url: story.imageURL) { DSImagePlaceholder() }
                    }
                }
                .clipShape(DesignSystem.Radius.shape(14))
            VStack(alignment: .leading, spacing: 0) {
                Text(story.title)
                    .textRole(.footnote, emphasized: true)
                    .foregroundStyle(theme.labelPrimary)
                if let month = story.monthLabel {
                    Text(month)
                        .textRole(.footnote)
                        .foregroundStyle(theme.labelSecondary)
                }
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// At the largest text sizes the words don't fit on the photo, so they sit under it.
    private func card(_ story: HomeStory) -> some View {
        let isLargeText = dynamicTypeSize.isAccessibilitySize
        let content = VStack(alignment: .leading, spacing: 0) {
            CDColor.pineGround
                .frame(height: height)
                .overlay {
                    if let photo {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity)
                    }
                }
                .overlay {
                    if !isLargeText {
                        LinearGradient(
                            stops: [
                                .init(color: CDColor.pineGround.opacity(0.05), location: 0.2),
                                .init(color: CDColor.pineGround.opacity(0.9), location: 1),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                }
                .overlay(alignment: .topLeading) { latest }
                .overlay(alignment: .bottomLeading) {
                    if !isLargeText {
                        text(story)
                    }
                }
                .clipped()
            if isLargeText {
                text(story)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CDColor.pineGround)
        .clipShape(DesignSystem.Radius.shape(26))
        // A filled photo overflows the card; only the card itself answers a tap.
        .contentShape(DesignSystem.Radius.shape(26))
        .animation(DesignSystem.Motion.enter, value: photo != nil)
        return Button { onOpen(story.id) } label: { content }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("\(story.title), the latest mission trip story"))
    }

    private var latest: some View {
        Text("Latest")
            .textRole(.footnote, emphasized: true)
            .foregroundStyle(CDColor.onHarvest)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.white.opacity(0.94), in: Capsule())
            .padding(12)
    }

    private func text(_ story: HomeStory) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\u{201C}\(story.quote)\u{201D}")
                .csDisplay(size: 40, lineHeight: 42, tracking: -0.4)
                .foregroundStyle(.white)
            if let madeBy = story.madeBy {
                Text(madeBy).textRole(.subheadline).foregroundStyle(CDColor.onScrimMuted)
            }
            if story.filmURL != nil {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill")
                        .foregroundStyle(CDColor.onHarvest)
                        .frame(width: 44, height: 44)
                        .background(.white, in: Circle())
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    Text("Watch the film").textRole(.subheadline, emphasized: true)
                }
                .foregroundStyle(.white)
                .accessibilityHidden(true)
            }
        }
        .multilineTextAlignment(.leading)
        .padding(18)
    }
}

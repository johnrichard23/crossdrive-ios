import DesignSystem
import SwiftUI

/// "Mission stories": the latest as one large card, then up to three before
/// it as covers. Each opens its story page. Shown when either is there, so
/// "See all" stays reachable when the latest story is left out.
struct HomeStories: View {
    nonisolated static let coverSize = CGSize(width: 160, height: 220)

    let story: HomeStory?
    var earlier: [HomeStory] = []
    let photo: UIImage?
    /// Cover photos ready before Home shows; the remote image is the fallback.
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
                covers.padding(.top, 14)
            }
        }
    }

    /// Covers to swipe through; stacked at accessibility sizes, where the
    /// words need the whole width.
    @ViewBuilder private var covers: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 14) {
                ForEach(earlier) { coverButton($0) }
            }
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(earlier) { coverButton($0) }
                }
                // Every cover as tall as the one with the longest title.
                .fixedSize(horizontal: false, vertical: true)
            }
            .scrollIndicators(.hidden)
            // The next cover shows up to the screen's edge, not the margin.
            .scrollClipDisabled()
        }
    }

    private func coverButton(_ story: HomeStory) -> some View {
        Button { onOpen(story.id) } label: { cover(story) }
            .buttonStyle(.plain)
    }

    /// At the largest text sizes the words sit under the photo, as on the latest card.
    private func cover(_ story: HomeStory) -> some View {
        let isLargeText = dynamicTypeSize.isAccessibilitySize
        let shape = DesignSystem.Radius.shape(18)
        return Group {
            if isLargeText {
                VStack(alignment: .leading, spacing: 0) {
                    coverPhoto(story)
                        .frame(height: Self.coverSize.height)
                        .clipped()
                    coverWords(story)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(CDColor.pineGround)
            } else {
                coverWords(story)
                    .frame(width: Self.coverSize.width, alignment: .leading)
                    .frame(
                        minHeight: Self.coverSize.height,
                        maxHeight: .infinity,
                        alignment: .bottomLeading
                    )
                    .background {
                        coverPhoto(story).overlay {
                            LinearGradient(
                                stops: [
                                    .init(color: CDColor.pineGround.opacity(0.05), location: 0.2),
                                    .init(color: CDColor.pineGround.opacity(0.85), location: 0.55),
                                    .init(color: CDColor.pineGround.opacity(0.95), location: 1),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                    }
            }
        }
        .clipShape(shape)
        // A filled photo overflows the cover; only the cover itself answers a tap.
        .contentShape(shape)
        .accessibilityElement(children: .combine)
    }

    private func coverPhoto(_ story: HomeStory) -> some View {
        CDColor.pineGround
            .overlay {
                if let ready = story.imageURL.flatMap({ tilePhotos[$0] }) {
                    Image(uiImage: ready).resizable().scaledToFill()
                } else {
                    DSRemoteImage(url: story.imageURL) { DSImagePlaceholder() }
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private func coverWords(_ story: HomeStory) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let kind = story.kind {
                Text(kind.tagLabel)
                    .textRole(.caption1)
                    .textCase(.uppercase)
                    .monospaced()
                    .foregroundStyle(CDColor.accentOnPine)
            }
            Text(story.title)
                .textRole(.headline)
                .foregroundStyle(.white)
        }
        .multilineTextAlignment(.leading)
        .padding(12)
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

import DesignSystem
import SwiftUI

/// A story's photos, full screen on Pine (board S20): close, "3 of 5", the
/// photo, its caption and the consent line, then a strip of every photo.
struct PhotoViewer: View {
    let story: Story

    @State private var index: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let thumbnailSize: CGFloat = 56

    init(story: Story, startIndex: Int = 0) {
        self.story = story
        _index = State(initialValue: startIndex)
    }

    static func caption(for photo: StoryMedia, storyTitle: String) -> String {
        let caption = photo.caption?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return caption.isEmpty ? storyTitle : caption
    }

    static func counter(index: Int, total: Int) -> String {
        String(localized: "\(index + 1) of \(total)")
    }

    /// At accessibility sizes a long caption would squeeze the photo away;
    /// VoiceOver still reads it whole as the photo's label.
    static func captionLineLimit(isAccessibilitySize: Bool) -> Int? {
        isAccessibilitySize ? 3 : nil
    }

    /// One photo needs no strip to pick from.
    static func showsStrip(photoCount: Int) -> Bool {
        photoCount > 1
    }

    private var photos: [StoryMedia] {
        story.photos
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            pages
            if photos.indices.contains(index) {
                captionBlock(photos[index])
            }
            if Self.showsStrip(photoCount: photos.count) {
                strip
            }
        }
        .background(CDColor.pineGround.ignoresSafeArea())
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                DSIcon(.system("xmark"), role: .body)
                    .foregroundStyle(CDColor.onPine)
                    // Larger would spill out of the circle; VoiceOver says "Close".
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .frame(
                        minWidth: DesignSystem.minTapTarget,
                        minHeight: DesignSystem.minTapTarget
                    )
                    .background(CDColor.pineBand, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Close"))
            Spacer()
        }
        .overlay {
            Text(Self.counter(index: index, total: photos.count))
                .textRole(.subheadline, emphasized: true)
                .foregroundStyle(CDColor.onPineMuted)
        }
        .screenMargins()
        .padding(.top, 8)
    }

    // MARK: - Photos

    private var pages: some View {
        TabView(selection: $index) {
            ForEach(Array(photos.enumerated()), id: \.element.id) { offset, photo in
                DSRemoteImage(
                    url: photo.url,
                    contentMode: .fit,
                    accessibilityLabel: Self.caption(for: photo, storyTitle: story.title)
                ) { DSImagePlaceholder() }
                    .tag(offset)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
    }

    private func captionBlock(_ photo: StoryMedia) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Self.caption(for: photo, storyTitle: story.title))
                .textRole(.headline)
                .foregroundStyle(CDColor.onPine)
                .lineLimit(
                    Self.captionLineLimit(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize)
                )
            Text("Shared with the families' consent.")
                .textRole(.footnote)
                .foregroundStyle(CDColor.onPineMuted)
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .screenMargins()
        .padding(.vertical, 16)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Strip

    private var strip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { offset, photo in
                        thumbnail(photo, at: offset)
                    }
                }
                .screenMargins()
                .padding(.vertical, 4)
            }
            .onChange(of: index) { _, index in
                withAnimation(reduceMotion ? nil : DesignSystem.Motion.enter) {
                    proxy.scrollTo(photos[index].id, anchor: .center)
                }
            }
        }
        .padding(.bottom, 12)
    }

    private func thumbnail(_ photo: StoryMedia, at offset: Int) -> some View {
        let isCurrent = offset == index
        return Button {
            withAnimation(reduceMotion ? nil : DesignSystem.Motion.settle) { index = offset }
        } label: {
            DSRemoteImage(url: photo.thumbnailURL ?? photo.url) { DSImagePlaceholder() }
                .frame(width: Self.thumbnailSize, height: Self.thumbnailSize)
                .clipShape(DesignSystem.Radius.shape(6))
                .opacity(isCurrent ? 1 : 0.6)
                .overlay {
                    if isCurrent {
                        DesignSystem.Radius.shape(6).stroke(CDColor.accentOnPine, lineWidth: 2)
                    }
                }
        }
        .buttonStyle(.plain)
        .id(photo.id)
        .accessibilityLabel(Text(Self.counter(index: offset, total: photos.count)))
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }
}

#Preview("Five photos") {
    let urls = (1 ... 5).map { URL(string: "https://picsum.photos/seed/cd\($0)/800/600") }
    PhotoViewer(
        story: Story(
            id: "p",
            title: "Kids' camp",
            summary: "",
            publishedAt: .now,
            paragraphs: [],
            media: urls.enumerated().compactMap { offset, url in
                url.map { StoryMedia(id: "\(offset)", kind: .photo, url: $0) }
            }
        ),
        startIndex: 2
    )
    .theme(.crossdrive)
}

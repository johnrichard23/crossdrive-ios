import DesignSystem
import SwiftUI

extension Story {
    /// Made-up stories shaped like the list (a large first card, then a film,
    /// a photo set and a plain story), so nothing moves when the real ones
    /// arrive. Their words are never read: they are redacted.
    static let placeholders: [Story] = {
        func story(_ id: String, _ kind: Kind?, media: [StoryMedia]) -> Story {
            Story(
                id: "placeholder-\(id)",
                kind: kind,
                title: "A story title",
                summary: "A line or two about what happened and who was there.",
                publishedAt: .distantPast,
                paragraphs: [],
                media: media
            )
        }
        func media(_ id: String, _ kind: StoryMedia.Kind) -> StoryMedia {
            // A host that is never asked: the placeholder shows instead.
            StoryMedia(id: id, kind: kind, url: URL(filePath: "/placeholder"))
        }
        let photos = (1 ... 4).map { media("photo-\($0)", .photo) }
        return [
            story("first", .trip, media: [media("film", .video)]),
            story("film", nil, media: [media("film", .video)]),
            story("photos", nil, media: photos),
            story("plain", .conference, media: []),
        ]
    }()
}

/// The list while it loads: the real card and rows with made-up words,
/// redacted and shimmering.
struct StoriesSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let stories = Story.placeholders
            StoryFeatureCard(story: stories[0], photo: nil)
            ForEach(stories.dropFirst()) { StoryRow(story: $0, isOnline: true) }
        }
        // Grey and faint, like the other skeletons.
        .saturation(0)
        .opacity(0.5)
        .dsLoading(true)
        .allowsHitTesting(false)
        .accessibilityLabel("Loading stories")
    }
}

#Preview("Loading") {
    ScrollView {
        StoriesSkeleton().screenMargins()
    }
    .theme(.crossdrive)
}

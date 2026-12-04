import Foundation

/// The only place `StoryDTO` and `Story` meet. A story that can't be read is dropped.
struct StoryMapper: Sendable {
    private let events = EventMapper()

    func model(from dto: StoryDTO) -> Story? {
        guard let id = dto.id, !id.isEmpty,
              let title = dto.title, !title.isEmpty,
              let publishedAt = EventMapper.date(dto.publishedAt)
        else { return nil }
        return Story(
            id: id,
            kind: dto.kind.flatMap(Story.Kind.init(rawValue:)),
            title: title,
            summary: dto.summary ?? "",
            byline: Self.text(dto.byline),
            publishedAt: publishedAt,
            paragraphs: (dto.paragraphs ?? []).filter { !$0.isEmpty },
            quote: Self.text(dto.quote),
            quoteCaption: Self.text(dto.quoteCaption),
            filmCredit: Self.text(dto.filmCredit),
            media: (dto.media ?? []).compactMap(media),
            nextTrip: dto.nextTrip.flatMap(events.model)
        )
    }

    /// The readable stories, in the server's order (newest first).
    func models(from dtos: [StoryDTO]) -> [Story] {
        dtos.compactMap(model)
    }

    private func media(from dto: StoryDTO.MediaDTO) -> StoryMedia? {
        // Photos of children need the family's consent before the app shows them.
        guard dto.hasConsent == true,
              let kind = dto.kind.flatMap(StoryMedia.Kind.init(rawValue:)),
              let url = Self.https(dto.url)
        else { return nil }
        return StoryMedia(
            id: Self.text(dto.id) ?? url.absoluteString,
            kind: kind,
            url: url,
            thumbnailURL: Self.https(dto.thumbnailURL),
            caption: Self.text(dto.caption)
        )
    }

    static func https(_ string: String?) -> URL? {
        string.flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
    }

    private static func text(_ string: String?) -> String? {
        string.flatMap { $0.isEmpty ? nil : $0 }
    }
}

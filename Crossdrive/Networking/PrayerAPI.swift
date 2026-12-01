import DataLayer
import Foundation

/// The Pray tab's endpoints. The people group of the day comes from Joshua
/// Project through the CrossDrive server, which holds the Joshua Project key.
struct PrayerAPI: Sendable {
    let client: any HTTPClient

    /// `GET /prayer` (public): today's item, the people group of the day and the
    /// prayer requests. Parts that can't be read are left out.
    func feed() async throws -> PrayFeed {
        let dto: PrayFeedDTO = try await client.send(.get("prayer"))
        return PrayFeed(
            today: dto.today.flatMap(Self.item),
            nation: dto.nation.flatMap(Self.nation),
            requests: (dto.requests ?? []).compactMap(Self.item)
                .sorted { ($0.postedAt ?? .distantPast) > ($1.postedAt ?? .distantPast) },
            prayedToday: Set((dto.prayedToday ?? []).filter { !$0.isEmpty })
        )
    }

    /// `POST /prayers/{id}/prayed` (signed in): counts this person once a day.
    func markPrayed(_ id: HomePrayer.ID) async throws {
        _ = try await client.send(
            .post("prayers/\(MinistriesAPI.pathSegment(id))/prayed", body: [String: String]())
        )
    }

    /// Only Joshua Project's own HTTPS links: the feed must not be able to make
    /// the phone fetch from, or open, any other host.
    private static func joshuaProject(_ url: URL) -> URL? {
        guard url.scheme == "https", let host = url.host()?.lowercased(),
              host == "joshuaproject.net" || host.hasSuffix(".joshuaproject.net")
        else { return nil }
        return url
    }

    /// Empty text reads as missing.
    private static func text(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty
        else { return nil }
        return value
    }

    private static func item(_ dto: PrayFeedDTO.ItemDTO) -> PrayerItem? {
        guard let id = dto.id, !id.isEmpty, let body = dto.body, !body.isEmpty else { return nil }
        return PrayerItem(
            prayer: HomePrayer(id: id, body: body, prayedCount: max(dto.prayedCount ?? 0, 0)),
            tag: dto.tag.flatMap { $0.isEmpty ? nil : $0 },
            postedAt: EventMapper.date(dto.postedAt)
        )
    }

    /// A photo is kept only when its licence lets the app show it.
    private static func nation(_ dto: PrayFeedDTO.NationDTO) -> NationToPray? {
        guard let id = dto.id, !id.isEmpty, let name = dto.name, !name.isEmpty,
              let country = dto.country, !country.isEmpty
        else { return nil }
        let photo = dto.photoLicensed == true
            ? dto.photoURL.flatMap(URL.init(string:)).flatMap(joshuaProject)
            : nil
        return NationToPray(
            prayer: HomePrayer(id: id, body: name, prayedCount: max(dto.prayedCount ?? 0, 0)),
            name: name,
            country: country,
            population: max(dto.population ?? 0, 0),
            percentEvangelical: min(max(dto.percentEvangelical ?? 0, 0), 100),
            photoURL: photo,
            photoCredit: photo == nil ? nil : dto.photoCredit,
            readMoreURL: dto.readMoreURL.flatMap(URL.init(string:)).flatMap(joshuaProject),
            summary: text(dto.summary),
            religion: text(dto.religion),
            language: text(dto.language),
            bibleStatus: text(dto.bibleStatus),
            prayerPoints: (dto.prayerPoints ?? []).compactMap(text)
        )
    }
}

/// Each part is read on its own, so one malformed part (or one bad request)
/// is left out instead of failing the whole tab.
private struct PrayFeedDTO: Decodable {
    var today: ItemDTO?
    var nation: NationDTO?
    var requests: [ItemDTO]?
    var prayedToday: [String]?

    private enum CodingKeys: String, CodingKey {
        case today, nation, requests, prayedToday
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        today = (try? container.decodeIfPresent(ItemDTO.self, forKey: .today)) ?? nil
        nation = (try? container.decodeIfPresent(NationDTO.self, forKey: .nation)) ?? nil
        requests = (try? container.decodeIfPresent([Lossy<ItemDTO>].self, forKey: .requests))?
            .flatMap { $0.compactMap(\.value) }
        prayedToday = (try? container.decodeIfPresent([Lossy<String>].self, forKey: .prayedToday))?
            .flatMap { $0.compactMap(\.value) }
    }

    /// One element of a list, `nil` when it can't be read.
    private struct Lossy<Value: Decodable>: Decodable {
        let value: Value?

        init(from decoder: any Decoder) throws {
            value = try? Value(from: decoder)
        }
    }

    struct ItemDTO: Decodable {
        var id: String?
        var body: String?
        var prayedCount: Int?
        var tag: String?
        var postedAt: String?
    }

    struct NationDTO: Decodable {
        var id: String?
        var name: String?
        var country: String?
        var population: Int?
        var percentEvangelical: Double?
        var photoURL: String?
        var photoLicensed: Bool?
        var photoCredit: String?
        var readMoreURL: String?
        var prayedCount: Int?
        var summary: String?
        var religion: String?
        var language: String?
        var bibleStatus: String?
        var prayerPoints: [String]?
    }
}

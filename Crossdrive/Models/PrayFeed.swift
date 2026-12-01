import Foundation

/// The Pray tab: the item CrossDrive picked for today, one people group to
/// pray for, and the prayer requests, newest first.
struct PrayFeed: Hashable, Sendable {
    var today: PrayerItem?
    var nation: NationToPray?
    var requests: [PrayerItem]
    /// Items the signed-in person already prayed for today, so "I prayed"
    /// stays on after the app restarts. Empty for a guest.
    var prayedToday: Set<HomePrayer.ID> = []

    var isEmpty: Bool {
        today == nil && nation == nil && requests.isEmpty
    }
}

/// A prayer item an admin posted, with what it is for.
struct PrayerItem: Identifiable, Hashable, Sendable {
    var prayer: HomePrayer
    /// "For the Behia trip", "Gatbo": what it belongs to, when it belongs to something.
    var tag: String?
    var postedAt: Date?

    var id: HomePrayer.ID {
        prayer.id
    }

    /// "2 days ago". `nil` when the server sent no date.
    func postedLabel(now: Date = .now) -> String? {
        guard let postedAt else { return nil }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "en_US")
        formatter.unitsStyle = .full
        return formatter.localizedString(for: postedAt, relativeTo: now)
    }
}

/// One people group to pray for today, from Joshua Project. The server only
/// sends a photo its licence lets the app show.
struct NationToPray: Hashable, Sendable {
    var prayer: HomePrayer
    var name: String
    var country: String
    var population: Int
    /// Share of the people who are evangelical Christians, from 0 to 100.
    var percentEvangelical: Double
    var photoURL: URL?
    var photoCredit: String?
    var readMoreURL: URL?
    /// Joshua Project's profile, shown on the people group's page.
    var summary: String?
    var religion: String?
    var language: String?
    var bibleStatus: String?
    var prayerPoints: [String] = []

    /// One labelled line each for what the server sent.
    struct Fact: Hashable, Sendable {
        let label: String
        let value: String
    }

    /// Main religion, language and Bible, in that order, skipping any missing.
    var facts: [Fact] {
        [
            religion.map { Fact(label: String(localized: "Main religion"), value: $0) },
            language.map { Fact(label: String(localized: "Language"), value: $0) },
            bibleStatus.map { Fact(label: String(localized: "Bible"), value: $0) },
        ]
        .compactMap(\.self)
    }

    /// "Philippines · 1.3 million people", or just the country without a population.
    var placeLine: String {
        guard population > 0 else { return country }
        let people = population.formatted(
            .number.locale(Locale(identifier: "en_US")).notation(.compactName)
                .precision(.fractionLength(0 ... 1))
        )
        .replacingOccurrences(of: "M", with: " million")
        .replacingOccurrences(of: "K", with: " thousand")
        return String(localized: "\(country) · \(people) people")
    }

    /// "Very few follow Jesus." below 1 in 100, else "About 4 in 100 follow Jesus."
    var followersLine: String {
        guard percentEvangelical >= 1 else { return String(localized: "Very few follow Jesus.") }
        return String(localized: "About \(Int(percentEvangelical.rounded())) in 100 follow Jesus.")
    }
}

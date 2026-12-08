import Foundation

/// What Home shows: the next trip, the latest story and up to three before it.
/// Any of them can be missing.
struct HomeSummary: Hashable, Sendable {
    var trip: HomeTrip?
    var latestStory: HomeStory?
    /// The stories before the latest, newest first, as covers. At most three.
    var earlierStories: [HomeStory] = []

    var isEmpty: Bool {
        trip == nil && latestStory == nil && earlierStories.isEmpty
    }
}

/// The next trip, with what is known about the person's place on it.
struct HomeTrip: Hashable, Sendable {
    var event: Event
    /// A town or area for the route line ("Magallanes"). Never the exact meeting
    /// point, which only people who are going may see.
    var fromPlace: String?
    /// `nil` for a guest.
    var registration: EventRegistration?
    /// Only present when the person is going.
    var meetup: EventMeetup?

    var bar: EventBar {
        event.bar(registration: registration)
    }

    var isGoing: Bool {
        if case .going = bar {
            true
        } else {
            false
        }
    }

    /// The team has the person's registration: pending, going or cancelled.
    var isYourEvent: Bool {
        switch bar {
        case .pending, .going, .cancelled: true
        case .register, .full, .waitlisted, .closed: false
        }
    }

    /// What is still open before the trip: the fee and the waiver. 0 unless going.
    var toDoCount: Int {
        guard case let .going(paid, waiverSigned) = bar else { return 0 }
        return (paid ? 0 : 1) + (waiverSigned ? 0 : 1)
    }

    /// "Starts in 16 days"; `nil` once the trip has started.
    func countdown(now: Date) -> String? {
        event.countdown(now: now)
    }

    /// The route line's two ends ("Magallanes", "Bagatao Island"); `nil` unless both are known.
    var route: (origin: String, destination: String)? {
        guard let origin = fromPlace, !origin.isEmpty, let destination = event.place,
              !destination.isEmpty
        else {
            return nil
        }
        return (origin, destination)
    }
}

/// The latest mission story, shown as the film card.
struct HomeStory: Identifiable, Hashable, Sendable {
    let id: String
    var kind: Story.Kind?
    var title: String
    /// The line on the card ("Salamat, Behia.").
    var quote: String
    /// "Made by the youth of Behia".
    var madeBy: String?
    var imageURL: URL?
    /// The film, opened in the system web view. HTTPS only.
    var filmURL: URL?
}

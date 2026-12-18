import DesignSystem
import SwiftUI

/// The pinned bar: price and note on the left, one action on the right. What it
/// offers depends on the trip and on whether the person is going.
struct EventPinnedBar: View {
    let detail: EventDetail
    let onRegister: () -> Void
    let onOpenTrip: () -> Void
    let onSeeOtherTrips: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let content = Self.content(for: detail)
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 14))
        return layout {
            VStack(alignment: .leading, spacing: 0) {
                if let title = content.title {
                    Text(title).textRole(.title3, emphasized: true)
                }
                if let note = content.note {
                    Text(note)
                        .textRole(.footnote)
                        .foregroundStyle(theme.labelSecondary)
                }
            }
            if let action = content.action {
                switch action.kind {
                case .register:
                    Button(action.title, action: onRegister).buttonStyle(.ds(.primary))
                case .openTrip:
                    Button(action.title, action: onOpenTrip).buttonStyle(.ds(.primary))
                case .seeOtherTrips:
                    Button(action.title, action: onSeeOtherTrips).buttonStyle(.ds(.tonal))
                }
            }
        }
        .screenMargins()
        .padding(.top, 14)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
    }

    struct Content {
        var title: String?
        var note: String?
        var action: (title: LocalizedStringKey, kind: Action)?
    }

    enum Action {
        case register
        case openTrip
        case seeOtherTrips
    }

    /// Nothing to say about payment on a free trip.
    private static func paymentNote(isPaid: Bool, event: Event) -> String? {
        guard event.fee != nil else { return nil }
        return isPaid ? "Paid" : "Not paid yet"
    }

    static func content(for detail: EventDetail) -> Content {
        let event = detail.event
        let price = event.fee?.formatted ?? "Free"
        switch detail.bar {
        case .register:
            return Content(
                title: price,
                note: event.payBeforeLabel,
                action: ("Register", .register)
            )
        case .full:
            return Content(
                title: "Trip is full",
                note: "We'll message you if a slot opens",
                action: ("Join the waitlist", .register)
            )
        case .waitlisted:
            return Content(
                title: "You're on the waitlist",
                note: "We'll message you if a slot opens",
                action: nil
            )
        case .closed:
            return Content(title: "Registration closed", note: nil, action: nil)
        case let .going(paid):
            return Content(
                title: price,
                note: paymentNote(isPaid: paid, event: event),
                action: ("Open my trip", .openTrip)
            )
        case .pending:
            return Content(
                title: price,
                note: paymentNote(isPaid: detail.registration?.isPaid == true, event: event),
                action: ("Open my trip", .openTrip)
            )
        case .cancelled:
            // Why it was cancelled sits in the page; nothing is left to pay.
            return Content(title: nil, note: nil, action: ("See other trips", .seeOtherTrips))
        }
    }
}

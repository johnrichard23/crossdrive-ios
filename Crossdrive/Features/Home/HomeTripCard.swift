import DesignSystem
import SwiftUI

/// The "Next event" card: the first day as a gold tile with the trip's name and
/// route, a row of fact chips, and the trip's photo with a frosted Details button.
/// Registering starts on Trip detail, so the card has no register button. For
/// someone going it is a ticket instead: photo, name, the trip's facts, and the
/// way into My trip below a tear line.
struct HomeTripCard: View {
    let trip: HomeTrip
    let photo: UIImage?
    let onOpenTrip: () -> Void
    /// Opens My trip; only shown when the person is going.
    var onOpenMyTrip: (() -> Void)?
    /// Opens Events at the open trips; only shown when the trip is cancelled.
    var onSeeOtherTrips: (() -> Void)?

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let photoHeight: CGFloat = 236
    /// Shorter than the guest photo: the going card leads with the facts.
    static let goingPhotoHeight: CGFloat = 196

    private var isLargeText: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    var body: some View {
        Group {
            if case let .cancelled(note) = trip.bar, let onSeeOtherTrips {
                // In place of the ticket: why, and where to go from here.
                VStack(spacing: 12) {
                    TripCancelledNote(
                        title: String(localized: "\(trip.event.title) is cancelled"),
                        note: note
                    )
                    Button("See other trips", action: onSeeOtherTrips)
                        .buttonStyle(.ds(.tonal))
                }
            } else if trip.isGoing, let onOpenMyTrip {
                going(onOpenMyTrip)
                    .background {
                        // On the shape only: the ticket notches must not cast a shadow.
                        DesignSystem.Radius.shape(28).fill(theme.surface)
                            .modifier(CardShadow())
                    }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    chips
                    photoButton
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(theme.surface, in: DesignSystem.Radius.shape(28))
                .modifier(CardShadow())
            }
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Going

    /// For someone going, a ticket: the trip's photo and name, the facts in two
    /// columns, then a tear line and the way into My trip.
    private func going(_ onOpenMyTrip: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onOpenTrip) { goingPhoto }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Details"))
                .accessibilityHint(Text("Opens \(trip.event.title)"))
                // Over the button, not in it: its "Details" label would hide the status.
                .overlay(alignment: .topLeading) {
                    if !isLargeText {
                        goingPill.padding(12).allowsHitTesting(false)
                    }
                }
            // At the largest sizes the pill doesn't fit on the photo, so it sits under it.
            if isLargeText {
                VStack(alignment: .leading, spacing: 8) {
                    MyTripStatusTag(status: .going, compact: true)
                    TimelineView(.everyMinute) { context in
                        if let countdown = trip.countdown(now: context.date) {
                            Text(countdown)
                                .textRole(.subheadline)
                                .foregroundStyle(theme.labelSecondary)
                        }
                    }
                }
                .padding(.horizontal, 4)
                .padding(.top, 14)
            }
            Text(trip.event.title)
                .textRole(.title3, emphasized: true)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 4)
                .padding(.vertical, 14)
            Rectangle().fill(theme.separator).frame(height: 1)
            factGrid
            TicketEdge(inset: 12, line: theme.separator)
                .padding(.vertical, 18)
            Button("Open my trip", action: onOpenMyTrip)
                .buttonStyle(.ds(.primary))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var factGrid: some View {
        LazyVGrid(columns: factColumns, alignment: .leading, spacing: 16) {
            ForEach(trip.ticketFacts, id: \.label) { fact in
                VStack(alignment: .leading, spacing: 2) {
                    Text(fact.label)
                        .textRole(.footnote)
                        .foregroundStyle(theme.labelSecondary)
                    Text(fact.value)
                        .textRole(.callout, emphasized: true)
                        .foregroundStyle(fact.isToDo ? CDColor.onHarvestSoft : theme
                            .labelPrimary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 16)
    }

    private var factColumns: [GridItem] {
        Array(
            repeating: GridItem(.flexible(), spacing: 16, alignment: .topLeading),
            count: isLargeText ? 1 : 2
        )
    }

    /// The trip's photo, inset in the card.
    private var goingPhoto: some View {
        CDColor.pineGround
            .frame(height: Self.goingPhotoHeight)
            .overlay {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .clipShape(DesignSystem.Radius.shape(20))
            .contentShape(DesignSystem.Radius.shape(20))
            .animation(DesignSystem.Motion.enter, value: photo != nil)
    }

    /// "✓ Going · Starts in 16 days", frosted so it reads on any photo.
    private var goingPill: some View {
        HStack(spacing: 6) {
            Label { Text("Going") } icon: { DSIcon(.check, role: .footnote) }
                .labelStyle(.titleAndIcon)
                .foregroundStyle(theme.success)
                .fixedSize()
            TimelineView(.everyMinute) { context in
                if let countdown = trip.countdown(now: context.date) {
                    HStack(spacing: 6) {
                        Text(verbatim: "·").accessibilityHidden(true)
                        Text(countdown)
                    }
                }
            }
        }
        .textRole(.footnote, emphasized: true)
        .foregroundStyle(theme.labelPrimary)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Header

    private var header: some View {
        let layout = isLargeText
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        return layout {
            CDDateTile(
                day: trip.event.startDayNumber,
                month: trip.event.startMonthAbbreviation,
                spokenMonth: trip.event.startMonthName
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(trip.event.title)
                    .textRole(.headline, emphasized: true)
                    .accessibilityAddTraits(.isHeader)
                if let line = placeLine {
                    Text(line)
                        .textRole(.subheadline)
                        .foregroundStyle(theme.labelSecondary)
                }
            }
        }
        .padding(.horizontal, 2)
    }

    /// "Magallanes to Bagatao Island", or just the place when the start is not known.
    private var placeLine: String? {
        if let route = trip.route {
            return String(localized: "\(route.origin) to \(route.destination)")
        }
        return trip.event.place
    }

    // MARK: - Chips

    private var chips: some View {
        CDFlowLayout(spacing: 6) {
            switch trip.bar {
            case .waitlisted:
                CDChip(text: String(localized: "On the waitlist"), tone: .status)
            case .closed:
                CDChip(text: String(localized: "Registration closed"), tone: .status)
            case .pending:
                CDChip(text: String(localized: "Waiting for a coordinator"), tone: .status)
            case .cancelled:
                CDChip(text: String(localized: "Cancelled"), tone: .status)
            case .register, .full, .going:
                EmptyView()
            }
            if let days = trip.event.daysAndNights {
                CDChip(text: days)
            }
            if let fee = trip.event.fee?.formatted {
                CDChip(text: fee)
            }
            if let slots = trip.event.slotsLabel {
                CDChip(text: slots)
            }
        }
    }

    // MARK: - Photo

    private var photoButton: some View {
        Button(action: onOpenTrip) {
            CDColor.pineGround
                .frame(height: Self.photoHeight)
                .overlay {
                    if let photo {
                        Image(uiImage: photo)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity)
                    }
                }
                .overlay(alignment: .bottomTrailing) { detailsPill.padding(12) }
                .clipShape(DesignSystem.Radius.shape(22))
                .animation(DesignSystem.Motion.enter, value: photo != nil)
                .contentShape(DesignSystem.Radius.shape(22))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Details"))
        .accessibilityHint(Text("Opens \(trip.event.title)"))
    }

    /// Frosted, so it reads as part of the photo and leaves the purple for real actions.
    private var detailsPill: some View {
        Text("Details")
            .textRole(.callout, emphasized: true)
            .foregroundStyle(theme.labelPrimary)
            .padding(.horizontal, 22)
            .frame(minHeight: DesignSystem.minTapTarget)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.14), radius: 8, y: 3)
    }
}

/// Shown when no trip is planned yet; the stories still show below it.
struct HomeNoTripCard: View {
    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("No trip planned yet.").textRole(.title3, emphasized: true)
            Text("When the team sets the dates, the next trip shows up here.")
                .textRole(.callout)
                .foregroundStyle(theme.labelSecondary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: DesignSystem.Radius.shape(theme.radius.card))
        .accessibilityElement(children: .combine)
    }
}

/// One label and value on the going ticket; a to-do shows in Harvest.
struct TicketFact {
    let label: String
    let value: String
    var isToDo = false
}

extension HomeTrip {
    /// Dates and meet time, meet point and destination, then what is left to do.
    /// A fact the team hasn't set yet is left out.
    var ticketFacts: [TicketFact] {
        var facts = [TicketFact(
            label: String(localized: "Dates"),
            value: event.dateRangeLabel
        )]
        if let meetup {
            facts.append(TicketFact(label: String(localized: "Meet time"), value: meetup.time))
            facts.append(TicketFact(label: String(localized: "Meet at"), value: meetup.point))
        }
        if let place = event.place, !place.isEmpty {
            facts.append(TicketFact(label: String(localized: "Going to"), value: place))
        }
        if toDoCount > 0 {
            let left = toDoCount == 1
                ? String(localized: "1 thing left")
                : String(localized: "\(toDoCount) things left")
            facts.append(TicketFact(
                label: String(localized: "Before you go"),
                value: left,
                isToDo: true
            ))
        }
        return facts
    }
}

/// The card's lift off the page: three soft layers in light. In dark a shadow
/// barely shows, so a faint edge keeps the card apart from the page.
private struct CardShadow: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if colorScheme == .dark {
            content
                .overlay(DesignSystem.Radius.shape(28).stroke(.white.opacity(0.06), lineWidth: 1))
                .shadow(color: .black.opacity(0.45), radius: 18, y: 18)
        } else {
            content
                .shadow(color: .black.opacity(0.06), radius: 1, y: 1)
                .shadow(color: .black.opacity(0.06), radius: 6, y: 6)
                .shadow(color: .black.opacity(0.10), radius: 18, y: 18)
        }
    }
}

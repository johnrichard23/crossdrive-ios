import DesignSystem
import SwiftUI

/// My trip when it was cancelled: why, and where to go from here.
struct MyTripCancelledSection: View {
    let note: String?
    let onSeeOtherTrips: (() -> Void)?

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 14) {
            TripCancelledNote(title: String(localized: "This trip is cancelled"), note: note)
            if let onSeeOtherTrips {
                Button("See other trips", action: onSeeOtherTrips)
                    .buttonStyle(.ds(.tonal))
            }
            if let url = TripLinks.messenger {
                Link("Message CrossDrive", destination: url)
                    .textRole(.subheadline, emphasized: true)
                    .foregroundStyle(theme.accent)
                    .frame(minHeight: DesignSystem.minTapTarget)
            }
        }
    }
}

/// My trip once it is over: the photo, where you went, and its story.
struct MyTripWentSection: View {
    let trip: MyTrip
    let showsStoryLink: Bool
    let onSeeOtherTrips: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            // The pine card is dark in both appearances, so its words and button are too.
            WentCard(trip: trip, showsStoryLink: showsStoryLink)
                .environment(\.colorScheme, .dark)
            if let onSeeOtherTrips {
                Button("See the next trip", action: onSeeOtherTrips)
                    .buttonStyle(.ds(.tonal))
            }
        }
    }
}

private struct WentCard: View {
    let trip: MyTrip
    let showsStoryLink: Bool

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DSRemoteImage(url: trip.event.heroImageURL) { DSImagePlaceholder() }
                .frame(height: 170)
                .clipShape(DesignSystem.Radius.shape(12))
                .accessibilityHidden(true)
            Text("You went to \(trip.event.place ?? trip.event.name)")
                .textRole(.title1, emphasized: true)
                .foregroundStyle(theme.labelPrimary)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 4)
            Text(trip.datesWithYear)
                .textRole(.subheadline)
                .foregroundStyle(theme.labelSecondary)
            if showsStoryLink, let storyID = trip.storyID {
                NavigationLink("Read the story", value: EventsRoute.story(storyID))
                    .buttonStyle(.ds(.primary))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(CDColor.pineBand, in: DesignSystem.Radius.shape(20))
    }
}

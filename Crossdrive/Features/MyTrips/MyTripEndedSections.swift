import DesignSystem
import SwiftUI

/// My trip when it was cancelled: why, and where to go from here.
struct MyTripCancelledSection: View {
    let note: String?
    let onSeeOtherTrips: (() -> Void)?

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("This trip is cancelled")
                    .textRole(.title3, emphasized: true)
                    .accessibilityAddTraits(.isHeader)
                if let note {
                    Text(note)
                        .textRole(.body)
                }
            }
            .foregroundStyle(CDColor.onNote)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(CDColor.noteFill, in: DesignSystem.Radius.shape(20))
            .overlay(DesignSystem.Radius.shape(20).stroke(
                CDColor.onNote.opacity(0.5),
                lineWidth: 1
            ))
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
    let onReadStory: ((Story.ID) -> Void)?
    let onSeeOtherTrips: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            // The pine card is dark in both appearances, so its words and button are too.
            WentCard(trip: trip, onReadStory: onReadStory)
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
    let onReadStory: ((Story.ID) -> Void)?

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
            Text(trip.dateRangeLabel)
                .textRole(.subheadline)
                .foregroundStyle(theme.labelSecondary)
            if let storyID = trip.storyID, let onReadStory {
                Button("Read the story") { onReadStory(storyID) }
                    .buttonStyle(.ds(.primary))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(CDColor.pineBand, in: DesignSystem.Radius.shape(20))
    }
}

import DesignSystem
import SwiftUI

/// The amber box that says a trip is cancelled, and why. Used on Home, Trip
/// detail and My trip, so it reads the same everywhere.
struct TripCancelledNote: View {
    let title: String
    let note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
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
        .overlay(DesignSystem.Radius.shape(20).stroke(CDColor.onNote.opacity(0.5), lineWidth: 1))
    }
}

/// Trip detail while a coordinator has not confirmed the registration yet.
struct TripPendingNote: View {
    private static let message: LocalizedStringKey = """
    You registered. A coordinator will check it. \
    The meeting point and schedule show once you are confirmed.
    """

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Waiting for a coordinator")
                .textRole(.headline, emphasized: true)
                .accessibilityAddTraits(.isHeader)
            Text(Self.message)
                .textRole(.subheadline)
        }
        .foregroundStyle(CDColor.onHarvestSoft)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(CDColor.harvestSoft, in: DesignSystem.Radius.shape(16))
    }
}

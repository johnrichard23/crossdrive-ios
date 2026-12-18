import DesignSystem
import SwiftUI

/// The Pine ticket on My trip: where and when to meet, then Directions and a
/// call to the lead. The time is the biggest thing on the screen.
struct MyTripMeetCard: View {
    let meetup: MyTrip.Meetup
    let lead: MyTrip.Lead?

    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Meet at")
                    .textRole(.footnote)
                    .foregroundStyle(CDColor.onPineMuted)
                Text(meetup.point)
                    .textRole(.title2, emphasized: true)
                    .foregroundStyle(CDColor.onPine)
                Text(MyTrip.time.format(meetup.startsAt))
                    .csDisplay(size: 64, lineHeight: 66, tracking: -1.9)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                CDDateStamp(text: MyTrip.longDay.format(meetup.startsAt))
                    .padding(.top, 6)
            }
            .accessibilityElement(children: .combine)

            TicketEdge(inset: 20)
                .padding(.vertical, 14)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { buttons }
                VStack(spacing: 10) { buttons }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CDColor.pineGround, in: DesignSystem.Radius.shape(20))
    }

    @ViewBuilder private var buttons: some View {
        if let url = mapsURL {
            Button("Directions") { openURL(url) }
                .buttonStyle(PineOutlineButtonStyle())
        }
        if let lead, let url = TripLinks.call(lead.phone) {
            Button("Call \(lead.name)") { openURL(url) }
                .buttonStyle(PineOutlineButtonStyle())
        }
    }

    private var mapsURL: URL? {
        TripLinks.maps(latitude: meetup.latitude, longitude: meetup.longitude, name: meetup.point)
    }
}

/// A dashed tear line with a notch cut at each end, like a ticket stub.
/// `inset` is the card's side padding, so the line and notches reach its edges.
struct TicketEdge: View {
    var inset: CGFloat = 0
    var line: Color = CDColor.pineDivider

    @Environment(\.theme) private var theme

    var body: some View {
        Line()
            .stroke(line, style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            .frame(height: 1.5)
            .padding(.horizontal, -inset)
            // Only the half on the card is drawn, so the card's shadow stays whole.
            .overlay(alignment: .leading) {
                notch.mask(alignment: .trailing) { Rectangle().frame(width: 9) }
                    .offset(x: -inset - 9)
            }
            .overlay(alignment: .trailing) {
                notch.mask(alignment: .leading) { Rectangle().frame(width: 9) }
                    .offset(x: inset + 9)
            }
            .accessibilityHidden(true)
    }

    private var notch: some View {
        // The inner shadow makes the notch read as cut out of the card, not drawn on it.
        Circle()
            .fill(theme.background.shadow(.inner(color: .black.opacity(0.10), radius: 1.5, y: 1)))
            .frame(width: 18, height: 18)
    }
}

/// A horizontal line across the card's width.
private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        }
    }
}

/// The outlined buttons on the Pine card.
struct PineOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textRole(.callout, emphasized: true)
            .foregroundStyle(CDColor.onPine)
            .frame(maxWidth: .infinity, minHeight: 44)
            .overlay(
                DesignSystem.Radius.shape(12).stroke(CDColor.pineLine, lineWidth: 1)
            )
            .contentShape(DesignSystem.Radius.shape(12))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

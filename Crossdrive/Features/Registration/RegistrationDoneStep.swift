import DesignSystem
import SwiftUI

/// "Your slot is saved" or "You're on the waiting list": a ticket with the
/// trip's facts above a tear line and, on a dark stub, when to pay and the
/// payment code. The buttons sit in the sheet's bottom bar.
struct RegistrationDoneStep: View {
    let viewModel: RegistrationViewModel

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var event: Event {
        viewModel.detail.event
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.doneTitle)
                    .textRole(.title1, emphasized: true)
                    .accessibilityAddTraits(.isHeader)
                Text(viewModel.doneSubtitle)
                    .textRole(.callout)
                    .foregroundStyle(theme.labelSecondary)
            }
            ticket
        }
    }

    // MARK: - Ticket

    private var ticket: some View {
        VStack(spacing: 0) {
            top
                .background(theme.surface)
                .clipShape(TicketHalf(notchesAt: .bottom), style: FillStyle(eoFill: true))
            stub
                .clipShape(TicketHalf(notchesAt: .top), style: FillStyle(eoFill: true))
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.08), radius: 1, y: 1)
        .shadow(color: .black.opacity(0.10), radius: 14, y: 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Your ticket for \(event.title)"))
    }

    private var top: some View {
        VStack(alignment: .leading, spacing: 0) {
            DSRemoteImage(url: event.heroImageURL)
                .frame(height: 120)
                .frame(maxWidth: .infinity)
                .clipShape(DesignSystem.Radius.shape(18))
                .accessibilityHidden(true)
            Text(event.title)
                .textRole(.title3, emphasized: true)
                .padding(.horizontal, 4)
                .padding(.vertical, 12)
            Rectangle().fill(theme.separator).frame(height: 1)
            grid(viewModel.doneFacts, spacing: 14) { fact in
                Text(fact.label).textRole(.footnote).foregroundStyle(theme.labelSecondary)
                Text(fact.value).textRole(.subheadline, emphasized: true)
            }
            .padding(.horizontal, 4)
            .padding(.top, 14)
        }
        .padding(EdgeInsets(top: 12, leading: 12, bottom: 18, trailing: 12))
    }

    /// Dark, with a faint photo of the team teaching behind the words.
    private var stub: some View {
        grid(viewModel.stubFacts, spacing: 16, mirrored: true) { fact in
            Text(fact.label).textRole(.footnote).foregroundStyle(CDColor.onScrimMuted)
            Text(fact.value)
                .textRole(.title3, emphasized: true)
                .foregroundStyle(fact.isToDo ? CDColor.harvest : CDColor.onPine)
        }
        .padding(EdgeInsets(top: 16, leading: 16, bottom: 18, trailing: 16))
        .background {
            // Sized by the words, not the photo; the photo only fills behind them.
            CDColor.pineGround
                .overlay {
                    StubPhoto()
                        .saturation(0)
                        .opacity(0.2)
                }
                .overlay {
                    LinearGradient(
                        stops: [
                            .init(color: CDColor.pineGround, location: 0),
                            .init(color: CDColor.pineGround, location: 0.3),
                            .init(color: CDColor.pineGround.opacity(0), location: 0.6),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
                .clipped()
        }
    }

    private func grid(
        _ facts: [TicketFact],
        spacing: CGFloat,
        mirrored: Bool = false,
        @ViewBuilder cell: @escaping (TicketFact) -> some View
    ) -> some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        // Mirrored: the second column hugs the right edge, like a ticket stub.
        let trailing = { (index: Int) in mirrored && columns == 2 && index % 2 == 1 }
        return LazyVGrid(
            columns: (0 ..< columns).map { column in
                GridItem(
                    .flexible(),
                    spacing: 16,
                    alignment: trailing(column) ? .topTrailing : .topLeading
                )
            },
            alignment: .leading,
            spacing: spacing
        ) {
            ForEach(Array(facts.enumerated()), id: \.element.label) { index, fact in
                VStack(alignment: trailing(index) ? .trailing : .leading, spacing: 2) {
                    cell(fact)
                }
                .multilineTextAlignment(trailing(index) ? .trailing : .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// The teaching photo as the stub's backdrop: mirrored so the teacher sits
/// right of centre, cropped from her hair down, and fading into the stub's
/// dark green on the left so the words there stay on plain dark.
private struct StubPhoto: View {
    /// The photo's width over its height (1400 × 933).
    private static let aspect: CGFloat = 1400 / 933
    /// Where the crop starts, as a share of the photo's height: just above her hair.
    private static let cropTop: CGFloat = 0.2

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let photoHeight = max(size.height, size.width / Self.aspect)
            let top = min(photoHeight * Self.cropTop, photoHeight - size.height)
            Image(decorative: "Onboarding/Teaching")
                .resizable()
                .scaledToFill()
                .scaleEffect(x: -1)
                .frame(width: size.width, height: size.height, alignment: .top)
                .offset(y: -top)
        }
    }
}

/// One half of the ticket: rounded on its outer side, with a notch cut at
/// each end of the tear line.
private struct TicketHalf: Shape {
    let notchesAt: VerticalEdge

    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 28
        let notch: CGFloat = 12
        let outer = notchesAt == .bottom
            ? RectangleCornerRadii(topLeading: radius, topTrailing: radius)
            : RectangleCornerRadii(bottomLeading: radius, bottomTrailing: radius)
        var path = Path(roundedRect: rect, cornerRadii: outer)
        let edgeY = notchesAt == .bottom ? rect.maxY : rect.minY
        for edgeX in [rect.minX, rect.maxX] {
            path.addEllipse(in: CGRect(
                x: edgeX - notch,
                y: edgeY - notch,
                width: notch * 2,
                height: notch * 2
            ))
        }
        return path
    }
}

// MARK: - Words

extension RegistrationViewModel {
    var isWaitlisted: Bool {
        result?.status == .waitlisted
    }

    /// The fee is shown and asked for only when there is one and a slot is saved.
    var asksToPay: Bool {
        !isWaitlisted && detail.event.fee != nil
    }

    var doneTitle: String {
        isWaitlisted
            ? String(localized: "You're on the waiting list")
            : String(localized: "Your slot is saved")
    }

    var doneSubtitle: String {
        let event = detail.event
        if isWaitlisted {
            return event.fee == nil
                ? String(localized: "We'll text you if a slot opens.")
                : String(localized: "You only pay if a slot opens for you.")
        }
        if event.fee != nil {
            return String(localized: "Pay by \(event.feeDueDateLabel) to keep it.")
        }
        return event.kind == .camp
            ? String(localized: "See you at the camp.")
            : String(localized: "A coordinator will confirm your slot.")
    }

    /// Above the tear line: dates, place, team and fee. A fact that isn't set is left out.
    var doneFacts: [TicketFact] {
        let event = detail.event
        var facts = [TicketFact(label: String(localized: "Dates"), value: event.dateRangeLabel)]
        if let place = event.place, !place.isEmpty {
            facts.append(TicketFact(label: String(localized: "Going to"), value: place))
        }
        let team: String? = switch form.role {
        case .anywhere: String(localized: "Wherever needed")
        case .team: selectedTeam?.name
        case nil: nil
        }
        if let team {
            facts.append(TicketFact(label: String(localized: "Your team"), value: team))
        }
        if let fee = event.fee {
            facts.append(TicketFact(label: String(localized: "Fee"), value: fee.formatted))
        }
        return facts
    }

    /// On the stub: when to pay and the code, or where a waiting-list place stands.
    var stubFacts: [TicketFact] {
        if isWaitlisted {
            return [
                TicketFact(
                    label: String(localized: "Status"),
                    value: String(localized: "Waiting list")
                ),
                TicketFact(
                    label: String(localized: "If a slot opens"),
                    value: String(localized: "We'll text you")
                ),
            ]
        }
        guard asksToPay else {
            return [TicketFact(
                label: String(localized: "Status"),
                value: String(localized: "Waiting for a coordinator")
            )]
        }
        var facts = [TicketFact(
            label: String(localized: "Pay by"),
            value: detail.event.feeDueDateLabel,
            isToDo: true
        )]
        if let code = result?.reference {
            facts.append(TicketFact(label: String(localized: "Payment code"), value: code))
        }
        return facts
    }
}

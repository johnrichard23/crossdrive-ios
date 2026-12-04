import DesignSystem
import SwiftUI

/// The people group of the day: Joshua Project's profile, a few facts, how to
/// pray, "I prayed", and their credit with a link back to their page.
struct NationDetailView: View {
    let viewModel: PrayViewModel
    let pray: (HomePrayer.ID) -> Void

    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .body) private var photoHeight: CGFloat = 200

    var body: some View {
        Group {
            if let nation = viewModel.state.value?.nation {
                page(nation).offlineNote()
            } else {
                DSStateView(
                    "This people group isn't available.",
                    message: "A new one shows on the Pray tab each day.",
                    systemImage: "heart"
                )
            }
        }
        .background(theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func page(_ nation: NationToPray) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if nation.photoURL != nil {
                    DSRemoteImage(url: nation.photoURL) { theme.surfacePressed }
                        .frame(maxWidth: .infinity)
                        .frame(height: photoHeight)
                        .clipShape(DesignSystem.Radius.shape(20))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(nation.name)
                        .textRole(.largeTitle, emphasized: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(nation.placeLine)
                        .textRole(.callout)
                        .foregroundStyle(theme.labelSecondary)
                    Text(nation.followersLine)
                        .textRole(.callout)
                        .foregroundStyle(theme.labelSecondary)
                }
                PrayRow(
                    prayer: nation.prayer,
                    hasPrayed: viewModel.hasPrayed(nation.prayer.id),
                    isProminent: true
                ) { pray(nation.prayer.id) }
                if !nation.facts.isEmpty {
                    facts(nation.facts)
                }
                if let summary = nation.summary {
                    section("About them") {
                        Text(summary)
                            .textRole(.body)
                            .textSelection(.enabled)
                    }
                }
                if !nation.prayerPoints.isEmpty {
                    section("How to pray") { prayerPoints(nation.prayerPoints) }
                }
                JoshuaProjectCredit(nation: nation)
                    .padding(.top, 4)
            }
            .screenMargins()
            .padding(.top, 12)
            .padding(.bottom, theme.spacing.groupGap)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func prayerPoints(_ points: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(point).textRole(.body)
                }
            }
        }
    }

    private func facts(_ facts: [NationToPray.Fact]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(facts.enumerated()), id: \.offset) { index, fact in
                if index > 0 {
                    Divider().overlay(theme.separator)
                }
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Text(fact.label).foregroundStyle(theme.labelSecondary)
                        Spacer(minLength: 12)
                        Text(fact.value).multilineTextAlignment(.trailing)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(fact.label).foregroundStyle(theme.labelSecondary)
                        Text(fact.value)
                    }
                }
                .textRole(.callout)
                .padding(.vertical, 12)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 16)
        .background(theme.surface, in: DesignSystem.Radius.shape(16))
        .overlay(DesignSystem.Radius.shape(16).stroke(theme.separator, lineWidth: 1))
    }

    private func section(
        _ title: LocalizedStringKey,
        @ViewBuilder content: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .textRole(.title2, emphasized: true)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(.top, 6)
    }
}

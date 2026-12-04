import DesignSystem
import SwiftUI

/// One prayer request on its own page: who posted it, when, the words in full
/// and a large "I prayed".
struct PrayerRequestView: View {
    let viewModel: PrayViewModel
    let id: HomePrayer.ID
    let pray: (HomePrayer.ID) -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        Group {
            if let item = viewModel.request(id) {
                page(item).offlineNote()
            } else {
                DSStateView(
                    "This request isn't available.",
                    message: "It may have been taken down.",
                    systemImage: "heart"
                )
            }
        }
        .background(theme.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func page(_ item: PrayerItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 10) {
                    Image("Logo/Mark")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                        .frame(width: 40, height: 40)
                        .background(CDColor.brandSoft, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("CrossDrive Missions")
                            .textRole(.callout, emphasized: true)
                        if let posted = item.postedLabel() {
                            Text("Posted \(posted)")
                                .textRole(.subheadline)
                                .foregroundStyle(theme.labelSecondary)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
                if let tag = item.tag {
                    PrayTag(text: tag)
                }
                Text(item.prayer.body)
                    .textRole(.title2, emphasized: true)
                    .textSelection(.enabled)
                PrayRow(
                    prayer: item.prayer,
                    hasPrayed: viewModel.hasPrayed(item.id),
                    isProminent: true
                ) { pray(item.id) }
                    .padding(.top, 6)
            }
            .screenMargins()
            .padding(.top, 12)
            .padding(.bottom, theme.spacing.groupGap)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

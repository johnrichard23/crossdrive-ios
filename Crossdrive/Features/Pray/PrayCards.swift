import DesignSystem
import SwiftUI

/// "I prayed", then "Prayed" once tapped, with how many people prayed beside it.
struct PrayRow: View {
    let prayer: HomePrayer
    let hasPrayed: Bool
    /// On the dark Pine panel the outline and words go light.
    var onPine = false
    /// The request's own page: a larger, filled button.
    var isProminent = false
    let action: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            Button(action: action) {
                Text(hasPrayed ? "Prayed" : "I prayed")
                    .textRole(isProminent ? .headline : .subheadline, emphasized: true)
                    .foregroundStyle(labelColor)
                    .padding(.horizontal, isProminent ? 22 : 16)
                    .frame(minHeight: isProminent ? 52 : 44)
                    .background(fill, in: Capsule())
                    .overlay(Capsule().stroke(outline, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(hasPrayed ? .isSelected : [])
            .sensoryFeedback(.success, trigger: hasPrayed) { _, prayed in prayed }
            if let label = prayer.prayedLabel {
                Text(label)
                    .textRole(.subheadline)
                    .foregroundStyle(onPine ? CDColor.onPineMuted : theme.labelSecondary)
            }
        }
    }

    private var labelColor: Color {
        if hasPrayed {
            return CDColor.onBrandSoft
        }
        if isProminent {
            return theme.onAccent
        }
        return onPine ? CDColor.onPine : theme.labelPrimary
    }

    private var fill: Color {
        if hasPrayed {
            return CDColor.brandSoft
        }
        return isProminent ? theme.accent : .clear
    }

    private var outline: Color {
        if hasPrayed || isProminent {
            return .clear
        }
        return onPine ? CDColor.pineLine : theme.labelSecondary
    }
}

/// What a prayer item belongs to: a trip, a ministry, the school fund.
struct PrayTag: View {
    let text: String
    var onPine = false

    var body: some View {
        Text(text)
            .textRole(.caption1, emphasized: true)
            .foregroundStyle(onPine ? CDColor.onHarvest : CDColor.onBrandSoft)
            .padding(.horizontal, onPine ? 8 : 9)
            .padding(.vertical, 3)
            .background(
                onPine ? CDColor.harvest : CDColor.brandSoft,
                in: RoundedRectangle(cornerRadius: onPine ? 4 : 99, style: .continuous)
            )
    }
}

/// Today's item: the one the CrossDrive team picked, on the dark Pine panel.
struct PrayTodayCard: View {
    let item: PrayerItem
    let hasPrayed: Bool
    let onPray: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let tag = item.tag {
                PrayTag(text: tag, onPine: true)
            }
            Text(item.prayer.body)
                .textRole(.title3, emphasized: true)
                .foregroundStyle(CDColor.onPine)
            PrayRow(prayer: item.prayer, hasPrayed: hasPrayed, onPine: true, action: onPray)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(CDColor.pineGround, in: DesignSystem.Radius.shape(20))
        .overlay(DesignSystem.Radius.shape(20).stroke(CDColor.lanesOnPine, lineWidth: 1))
    }
}

/// The people group of the day, from Joshua Project, with its credit and a
/// link back to their page, as their terms ask.
struct PrayNationCard: View {
    let nation: NationToPray
    let hasPrayed: Bool
    let onPray: () -> Void

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var photoSize: CGFloat = 72

    /// At accessibility sizes the photo sits above the words, and the credit
    /// wraps, so no word breaks in the middle.
    private var isLarge: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    private var headerLayout: AnyLayout {
        isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 12))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(value: PrayRoute.nation) {
                header
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("Opens more about this people group"))
            PrayRow(prayer: nation.prayer, hasPrayed: hasPrayed, action: onPray)
            JoshuaProjectCredit(nation: nation)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: DesignSystem.Radius.shape(20))
        .overlay(DesignSystem.Radius.shape(20).stroke(theme.separator, lineWidth: 1))
    }

    private var header: some View {
        HStack(spacing: 8) {
            headerLayout {
                DSRemoteImage(url: nation.photoURL) {
                    theme.surfacePressed.overlay {
                        DSIcon(.people, role: .title3).foregroundStyle(theme.labelTertiary)
                    }
                }
                .frame(width: isLarge ? 72 : photoSize, height: isLarge ? 72 : photoSize)
                .clipShape(DesignSystem.Radius.shape(12))
                .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(nation.name)
                        .textRole(.title2, emphasized: true)
                    Text(nation.placeLine)
                        .textRole(.subheadline)
                        .foregroundStyle(theme.labelSecondary)
                    Text(nation.followersLine)
                        .textRole(.subheadline)
                        .foregroundStyle(theme.labelSecondary)
                }
            }
            Spacer(minLength: 0)
            DSIcon(.chevronRight, role: .body)
                .foregroundStyle(theme.labelTertiary)
                .accessibilityHidden(true)
        }
        .foregroundStyle(theme.labelPrimary)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// "Data provided by Joshua Project · Read more", and the photo's credit, as
/// Joshua Project's terms ask wherever their data shows.
struct JoshuaProjectCredit: View {
    let nation: NationToPray

    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isLarge: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    private var creditLayout: AnyLayout {
        isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(spacing: 4))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let credit = nation.photoCredit {
                Text("Photo: \(credit)")
            }
            creditLayout {
                Text("Data provided by")
                if let site = TripLinks.joshuaProject {
                    Link("Joshua Project", destination: site)
                        .foregroundStyle(theme.accent)
                } else {
                    Text("Joshua Project")
                }
                if let more = nation.readMoreURL {
                    if !isLarge {
                        Text("·")
                    }
                    Link("Read more", destination: more)
                        .foregroundStyle(theme.accent)
                }
            }
        }
        .textRole(.caption1)
        .foregroundStyle(theme.labelSecondary)
        .tint(theme.accent)
    }
}

/// A prayer request in the list: what it's for, the words, when it was posted
/// and "I prayed". The words open the request's own page.
struct PrayRequestCard: View {
    let item: PrayerItem
    let hasPrayed: Bool
    let onPray: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(value: PrayRoute.request(item.id)) {
                VStack(alignment: .leading, spacing: 8) {
                    // Every card keeps the tag's row, so the cards in a row line up.
                    PrayTag(text: item.tag ?? " ")
                        .opacity(item.tag == nil ? 0 : 1)
                        .accessibilityHidden(item.tag == nil)
                    Text(item.prayer.body)
                        .textRole(.headline, emphasized: true)
                        .foregroundStyle(theme.labelPrimary)
                        .lineLimit(3, reservesSpace: true)
                        .multilineTextAlignment(.leading)
                    if let posted = item.postedLabel() {
                        Text("CrossDrive Missions · \(posted)")
                            .textRole(.footnote)
                            .foregroundStyle(theme.labelSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint(Text("Opens the request"))
            PrayRow(prayer: item.prayer, hasPrayed: hasPrayed, action: onPray)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface, in: DesignSystem.Radius.shape(20))
        .overlay(DesignSystem.Radius.shape(20).stroke(theme.separator, lineWidth: 1))
    }
}

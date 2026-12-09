import DesignSystem
import SwiftUI

/// About CrossDrive Missions (board S30): the mission in the owner's words, how
/// each trip works with a local church, and the ways to reach the team. Needs
/// no account and no network.
struct AboutView: View {
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL

    static func versionLine(_ version: String?) -> String {
        guard let version else { return String(localized: "CrossDrive") }
        return String(localized: "CrossDrive \(version)")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Image("Logo/Lockup")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 128)
                    .accessibilityLabel(Text("CrossDrive Missions"))
                Text("All for Him, all through Him.")
                    .textRole(.title1, emphasized: true)
                    .foregroundStyle(theme.labelPrimary)
                    .accessibilityAddTraits(.isHeader)
                // The owner's own wording; keep it exactly as written.
                Text(
                    """
                    Bringing the powerful message of the Gospel to the less reached, most vulnerable and to the places \
                    where Christ has not been named yet, for the glory of God and for His love to all the people.
                    """
                )
                .textRole(.subheadline)
                .foregroundStyle(theme.labelSecondary)
                churches
                linksGroup
                Text(Self.versionLine(
                    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
                ))
                .textRole(.footnote)
                .foregroundStyle(theme.labelSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
            }
            .screenMargins()
            .padding(.top, 8)
            .padding(.bottom, theme.spacing.groupGap)
        }
        .background(theme.background)
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var churches: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Working with local churches")
                .textRole(.headline)
                .foregroundStyle(theme.labelPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(
                """
                On every mission trip, we partner with a local church near the area. When our team leaves, that \
                church keeps the Bible studies and the teaching of kids about Jesus going.
                """
            )
            .textRole(.body)
            .foregroundStyle(theme.labelSecondary)
        }
        .padding(.top, 6)
    }

    private var linksGroup: some View {
        VStack(spacing: 0) {
            NavigationLink {
                ContactLegalView()
            } label: {
                linkRow("Contact and legal", icon: .chevronRight)
            }
            .buttonStyle(.plain)
            if let url = TripLinks.facebook {
                Divider().overlay(theme.surfacePressed)
                Button { openURL(url) } label: {
                    linkRow("Our Facebook page", icon: .system("arrow.up.right"))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens Facebook")
            }
        }
        .background(theme.surface, in: DesignSystem.Radius.shape(20))
        .padding(.top, 14)
    }

    private func linkRow(_ title: LocalizedStringKey, icon: DSIcon.Source) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .textRole(.body)
                .foregroundStyle(theme.labelPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            DSIcon(icon, role: .subheadline)
                .foregroundStyle(theme.labelTertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

#Preview {
    NavigationStack { AboutView() }
        .theme(.crossdrive)
}

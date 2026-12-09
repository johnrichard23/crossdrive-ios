import DesignSystem
import SwiftUI
import UIKit

/// Contact and legal (board S30b): the team's address with Write and Copy, then
/// Terms and Privacy policy. Needs no account and no network to show.
struct ContactLegalView: View {
    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @State private var page: Page?
    @State private var toast: DSToast?

    /// A legal page that opens in the system web view.
    struct Page: Identifiable, Equatable {
        let title: String
        let url: URL
        var id: URL {
            url
        }
    }

    /// The Mail link for an address, or nil when it can't be one.
    static func mailto(_ address: String) -> URL? {
        guard address.contains("@"), !address.contains(where: \.isWhitespace) else { return nil }
        return URL(string: "mailto:\(address)")
    }

    /// Only the pages that have an address show; Terms come first.
    static func legalLinks(terms: URL?, privacy: URL?) -> [Page] {
        [
            terms.map { Page(title: String(localized: "Terms"), url: $0) },
            privacy.map { Page(title: String(localized: "Privacy policy"), url: $0) },
        ].compactMap(\.self)
    }

    private var legal: [Page] {
        Self.legalLinks(terms: TripLinks.terms, privacy: TripLinks.privacyPolicy)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if let email = TripLinks.contactEmail {
                    sectionTitle("Contact the team")
                    contactCard(email)
                }
                if !legal.isEmpty {
                    sectionTitle("Legal").padding(.top, 14)
                    legalGroup
                }
            }
            .screenMargins()
            .padding(.top, 8)
            .padding(.bottom, theme.spacing.groupGap)
        }
        .background(theme.background)
        .navigationTitle("Contact and legal")
        .navigationBarTitleDisplayMode(.inline)
        .dsToast($toast)
        .sheet(item: $page) { page in
            SafariView(url: page.url).ignoresSafeArea()
        }
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .textRole(.footnote)
            .foregroundStyle(theme.labelSecondary)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 4)
    }

    private func contactCard(_ email: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Email")
                .textRole(.footnote)
                .foregroundStyle(theme.labelSecondary)
            Text(email)
                .textRole(.headline)
                .foregroundStyle(theme.labelPrimary)
                .textSelection(.enabled)
            HStack(spacing: 10) {
                if let url = Self.mailto(email) {
                    Button { openURL(url) } label: {
                        Text("Write").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.ds(.primary))
                }
                Button {
                    UIPasteboard.general.string = email
                    toast = .info(String(localized: "Address copied"))
                } label: {
                    Text("Copy").frame(maxWidth: .infinity)
                }
                .buttonStyle(.ds(.tonal))
            }
            .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(theme.surface, in: DesignSystem.Radius.shape(20))
    }

    private var legalGroup: some View {
        VStack(spacing: 0) {
            ForEach(Array(legal.enumerated()), id: \.element.id) { offset, item in
                if offset > 0 {
                    Divider().overlay(theme.surfacePressed)
                }
                Button { page = item } label: {
                    HStack(spacing: 12) {
                        Text(item.title)
                            .textRole(.body)
                            .foregroundStyle(theme.labelPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        DSIcon(.chevronRight, role: .subheadline)
                            .foregroundStyle(theme.labelTertiary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens in the app's web view")
            }
        }
        .background(theme.surface, in: DesignSystem.Radius.shape(20))
    }
}

#Preview {
    NavigationStack { ContactLegalView() }
        .theme(.crossdrive)
}

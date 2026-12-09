import DesignSystem
import SwiftUI

/// Privacy and data (board S29, states ST14): what we keep, asking for a copy
/// by email, the privacy policy, and deleting the account after a confirm.
struct PrivacyDataView: View {
    @State private var viewModel: PrivacyDataViewModel
    @State private var confirmsDelete = false
    @State private var policy: ContactLegalView.Page?
    @State private var toast: DSToast?

    @Environment(\.theme) private var theme
    @Environment(\.openURL) private var openURL
    @Environment(\.isOnline) private var isOnline

    init(viewModel: PrivacyDataViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(
                    // swiftlint:disable:next line_length
                    "We keep your name, contact details, registrations and the gifts you tell us about. Only the trip coordinators see medical notes and emergency contacts."
                )
                .textRole(.body)
                .foregroundStyle(theme.labelSecondary)
                dataGroup
                deleteGroup
            }
            .screenMargins()
            .padding(.top, 8)
            .padding(.bottom, theme.spacing.groupGap)
        }
        .background(theme.background)
        .navigationTitle("Privacy and data")
        .navigationBarTitleDisplayMode(.large)
        // Leaving mid-delete would hide whether it worked.
        .navigationBarBackButtonHidden(viewModel.isDeleting)
        .offlineNote(Text("You're offline. Deleting your account needs a connection."))
        .dsToast($toast)
        .sheet(item: $policy) { page in
            SafariView(url: page.url).ignoresSafeArea()
        }
        .confirmationDialog(
            "Delete your account?",
            isPresented: $confirmsDelete,
            titleVisibility: .visible
        ) {
            Button("Delete my account", role: .destructive) {
                Task { await viewModel.deleteAccount() }
            }
            Button("Keep my account", role: .cancel) {}
        } message: {
            Text(
                "Your registrations and gift notes go with it, and you'll be signed out. This can't be undone."
            )
        }
    }

    // MARK: - Your data

    @ViewBuilder private var dataGroup: some View {
        let email = TripLinks.contactEmail
        let request = PrivacyDataViewModel.dataRequestURL(to: email)
        VStack(spacing: 0) {
            if let request, let email {
                Button { requestData(request, email: email) } label: {
                    row(icon: .mail, title: "Request my data", detail: "We'll email you a copy")
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens your mail app")
            }
            if let url = TripLinks.privacyPolicy {
                if request != nil {
                    Divider().overlay(theme.surfacePressed).padding(.leading, 46)
                }
                Button {
                    policy = ContactLegalView.Page(
                        title: String(localized: "Privacy policy"),
                        url: url
                    )
                } label: {
                    row(
                        icon: .system("book.closed"),
                        title: "Privacy policy",
                        trailing: .chevronRight
                    )
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens in the app's web view")
            }
        }
        .background(theme.surface, in: DesignSystem.Radius.shape(20))
    }

    private func requestData(_ url: URL, email: String) {
        openURL(url) { opened in
            if !opened {
                toast = .info(String(localized: "Email \(email) to ask for your data."))
            }
        }
    }

    // MARK: - Delete

    private var deleteGroup: some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if viewModel.isDeleting {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Deleting your account…")
                            .textRole(.body)
                            .foregroundStyle(theme.labelSecondary)
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                    .accessibilityElement(children: .combine)
                } else {
                    Button { confirmsDelete = true } label: {
                        Text("Delete my account")
                            .textRole(.body)
                            .foregroundStyle(theme.destructive)
                            .padding(.leading, 50)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!isOnline)
                    .opacity(isOnline ? 1 : 0.55)
                }
            }
            .background(theme.surface, in: DesignSystem.Radius.shape(20))
            if viewModel.deleteFailed {
                Text("Couldn't delete your account. Check your connection, then try again.")
                    .textRole(.subheadline)
                    .foregroundStyle(theme.destructive)
                    .padding(.horizontal, 4)
            }
        }
        .padding(.top, 10)
        .onChange(of: viewModel.deleteFailed) { _, failed in
            if failed {
                AccessibilityNotification.Announcement(
                    String(
                        localized: "Couldn't delete your account. Check your connection, then try again."
                    )
                ).post()
            }
        }
    }

    // MARK: - Pieces

    private func row(
        icon: DSIcon.Source,
        title: LocalizedStringKey,
        detail: LocalizedStringKey? = nil,
        trailing: DSIcon.Source? = nil
    ) -> some View {
        HStack(spacing: 12) {
            DSIcon(icon, role: .body)
                .frame(width: 24)
                .foregroundStyle(theme.labelSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .textRole(.body)
                    .foregroundStyle(theme.labelPrimary)
                if let detail {
                    Text(detail)
                        .textRole(.subheadline)
                        .foregroundStyle(theme.labelSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let trailing {
                DSIcon(trailing, role: .subheadline)
                    .foregroundStyle(theme.labelTertiary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

#Preview {
    NavigationStack {
        PrivacyDataView(viewModel: PrivacyDataViewModel(deleteAccount: {}))
    }
    .theme(.crossdrive)
}

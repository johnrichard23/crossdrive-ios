import DesignSystem
import SwiftUI

/// Edit profile (board S26, states ST13), a sheet over Profile: Cancel and
/// Done in the bar, the initials, then label-left rows with hairlines.
struct EditProfileView: View {
    @State private var viewModel: EditProfileViewModel
    @State private var confirmsDiscard = false
    @FocusState private var focus: MemberProfile.Field?

    @Environment(\.theme) private var theme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isOnline) private var isOnline
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var labelWidth: CGFloat = 92
    @ScaledMetric(relativeTo: .title) private var avatarSize: CGFloat = 80

    init(viewModel: EditProfileViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            content
                .background(theme.surface)
                .navigationTitle("Edit profile")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbar }
        }
        .interactiveDismissDisabled(viewModel.hasChanges || viewModel.isSaving)
        .confirmationDialog(
            "Discard your changes?",
            isPresented: $confirmsDiscard,
            titleVisibility: .visible
        ) {
            Button("Discard changes", role: .destructive) { dismiss() }
            Button("Keep editing", role: .cancel) {}
        }
        .task { await viewModel.load() }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") {
                if viewModel.hasChanges {
                    confirmsDiscard = true
                } else {
                    dismiss()
                }
            }
            .disabled(viewModel.isSaving)
        }
        ToolbarItem(placement: .confirmationAction) {
            if viewModel.isSaving {
                ProgressView().accessibilityLabel("Saving")
            } else {
                Button("Done", action: save)
                    .fontWeight(.semibold)
                    .disabled(!viewModel.hasChanges || !isOnline)
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch viewModel.state {
        case .loading:
            form(isPlaceholder: true)
                .redacted(reason: .placeholder)
                .dsLoading(true)
                .disabled(true)
                .accessibilityLabel("Loading your profile")
        case .loaded:
            form(isPlaceholder: false)
                .offlineNote(Text("You're offline. Saving needs a connection."))
        case .offline:
            problem("You're offline. Your profile loads when you're back online.")
        case .failed:
            problem("Couldn't load your profile.")
        }
    }

    // MARK: - Form

    private func form(isPlaceholder: Bool) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                avatar(ProfileSummary
                    .initials(of: isPlaceholder ? "Joy Bañares" : viewModel.draft.name))
                hairline
                field(
                    .name,
                    "Name",
                    text: $viewModel.draft.name,
                    content: .name,
                    keyboard: .default
                )
                field(
                    .mobile,
                    "Mobile",
                    text: $viewModel.draft.mobile,
                    content: .telephoneNumber,
                    keyboard: .phonePad
                )
                row(label: "Email") {
                    Text(isPlaceholder ? "joy@example.com" : viewModel.draft.email)
                        .foregroundStyle(theme.labelSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                emergencyContact
                if viewModel.saveFailed {
                    Text("Couldn't save your changes. Check your connection, then try again.")
                        .textRole(.subheadline)
                        .foregroundStyle(theme.destructive)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .screenMargins()
                        .padding(.top, 16)
                }
            }
            .padding(.bottom, theme.spacing.groupGap)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder private var emergencyContact: some View {
        Text("Emergency contact")
            .textRole(.headline, emphasized: true)
            .foregroundStyle(theme.labelPrimary)
            .accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .screenMargins()
            .padding(.top, 24)
            .padding(.bottom, 8)
        hairline
        field(
            .emergencyName,
            "Name",
            text: $viewModel.draft.emergencyName,
            content: .name,
            keyboard: .default
        )
        field(
            .emergencyMobile,
            "Mobile",
            text: $viewModel.draft.emergencyMobile,
            content: nil,
            keyboard: .phonePad
        )
    }

    private func avatar(_ initials: String) -> some View {
        ZStack {
            Circle().fill(CDColor.brandSoft)
            if initials.isEmpty {
                DSIcon(.user, role: .title1)
            } else {
                Text(initials).textRole(.title1, emphasized: true)
            }
        }
        .foregroundStyle(CDColor.onBrandSoft)
        .frame(width: avatarSize, height: avatarSize)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        .accessibilityHidden(true)
    }

    private func field(
        _ field: MemberProfile.Field,
        _ label: LocalizedStringKey,
        text: Binding<String>,
        content: UITextContentType?,
        keyboard: UIKeyboardType
    ) -> some View {
        let spoken: LocalizedStringKey = switch field {
        case .emergencyName: "Emergency contact name"
        case .emergencyMobile: "Emergency contact mobile"
        case .name, .mobile: label
        }
        return row(label: label, error: viewModel.errors[field]) {
            TextField(
                text: text,
                prompt: keyboard == .phonePad ? Text(verbatim: "0917 123 4567") : nil
            ) { Text(spoken) }
                .accessibilityLabel(spoken)
                .focused($focus, equals: field)
                .textContentType(content)
                .keyboardType(keyboard)
                .textInputAutocapitalization(keyboard == .phonePad ? .never : .words)
                .autocorrectionDisabled()
                .foregroundStyle(theme.labelPrimary)
                .tint(theme.accent)
        }
    }

    /// The label on the left; above the value at the largest text sizes.
    private func row(
        label: LocalizedStringKey,
        error: String? = nil,
        @ViewBuilder value: () -> some View
    ) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        return VStack(alignment: .leading, spacing: 4) {
            layout {
                Text(label)
                    .foregroundStyle(theme.labelSecondary)
                    .frame(
                        width: typeSize.isAccessibilitySize ? nil : labelWidth,
                        alignment: .leading
                    )
                    .accessibilityHidden(true)
                value()
            }
            .textRole(.body)
            if let error {
                Text(error)
                    .textRole(.footnote)
                    .foregroundStyle(theme.destructive)
                    .padding(.leading, typeSize.isAccessibilitySize ? 0 : labelWidth + 12)
            }
        }
        .padding(.vertical, 12)
        .frame(minHeight: 48)
        .screenMargins()
        .overlay(alignment: .bottom) { hairline }
    }

    private var hairline: some View {
        Rectangle().fill(theme.border).frame(height: 1 / 3)
    }

    // MARK: - Couldn't load

    private func problem(_ message: LocalizedStringKey) -> some View {
        VStack(spacing: 4) {
            Text(message)
                .textRole(.body)
                .foregroundStyle(theme.labelSecondary)
                .multilineTextAlignment(.center)
            Button("Try again") { Task { await viewModel.load() } }
                .textRole(.body, emphasized: true)
                .foregroundStyle(theme.accent)
                .frame(minHeight: DesignSystem.minTapTarget)
        }
        .screenMargins()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Actions

    private func save() {
        Task {
            if await viewModel.save() {
                dismiss()
            } else if let field = viewModel.firstErrorField {
                focus = field
            } else if viewModel.saveFailed {
                AccessibilityNotification.Announcement(
                    String(
                        localized: "Couldn't save your changes. Check your connection, then try again."
                    )
                ).post()
            }
        }
    }
}

#Preview {
    EditProfileView(viewModel: EditProfileViewModel(
        fetch: {
            MemberProfile(
                name: "Joy Bañares",
                mobile: "09175550142",
                email: "joy@example.com",
                emergencyName: "Liza Bañares",
                emergencyMobile: "09175550198"
            )
        },
        update: { _ in },
        onSaved: { _ in }
    ))
}

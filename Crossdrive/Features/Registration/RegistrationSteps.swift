import DesignSystem
import SwiftUI

// MARK: - Role (trips only)

struct RegistrationRoleStep: View {
    @Bindable var viewModel: RegistrationViewModel

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            RegistrationHeading(
                "How will you help?",
                subtitle: "Pick a team, or let the coordinators place you on the day."
            )
            DSBanner(String(localized: "Mission trips are for ages 18 and up."))
            card(RegistrationChoice(
                role: .anywhere,
                icon: .globe,
                name: String(localized: "Wherever I'm needed"),
                summary: String(localized: "The coordinators place you on the day")
            ))
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(viewModel.detail.roles) { role in
                    card(RegistrationChoice(
                        role: .team(role.id),
                        icon: EventIcon.source(for: role.iconKey),
                        name: role.name,
                        summary: role.summary,
                        slots: role.slotsLabel,
                        isFull: role.isFull
                    ))
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(Text("Teams"))
            if let error = viewModel.errors[.role] {
                RegistrationError(error)
                    .id(RegistrationView.id(.role))
            }
        }
    }

    private var columns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: count)
    }

    private func card(_ choice: RegistrationChoice) -> some View {
        RegistrationChoiceCard(choice: choice, isSelected: viewModel.form.role == choice.role) {
            viewModel.choose(choice.role)
        }
    }
}

/// One answer to "How will you help?".
struct RegistrationChoice {
    var role: RegistrationForm.Role
    var icon: DSIcon.Source
    var name: String
    var summary: String
    var slots: String?
    var isFull = false
}

/// "Wherever I'm needed" is a row; a team is a card in the grid. A full team
/// shows "Full" and can't be picked.
struct RegistrationChoiceCard: View {
    let choice: RegistrationChoice
    let isSelected: Bool
    let onSelect: () -> Void

    @Environment(\.theme) private var theme

    private var isRow: Bool {
        choice.role == .anywhere
    }

    var body: some View {
        Button(action: onSelect) {
            content
                .foregroundStyle(theme.labelPrimary)
                .frame(maxWidth: .infinity, minHeight: isRow ? 0 : 120, alignment: .topLeading)
                .padding(12)
                .background(
                    isSelected ? CDColor.brandSoft : theme.surface,
                    in: DesignSystem.Radius.shape(16)
                )
                .overlay {
                    DesignSystem.Radius.shape(16)
                        .strokeBorder(
                            isSelected ? theme.accent : theme.border,
                            lineWidth: isSelected ? 2 : 1
                        )
                }
                .overlay(alignment: .topTrailing) { checkBadge }
                .opacity(choice.isFull ? 0.7 : 1)
        }
        .buttonStyle(.plain)
        .disabled(choice.isFull)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint(choice.isFull ? Text("This team is full") : Text(""))
    }

    private var content: some View {
        let layout = isRow
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
        return layout {
            DSIcon(choice.icon, role: .body)
                .foregroundStyle(CDColor.onBrandSoft)
                .frame(width: 36, height: 36)
                .background(
                    isSelected ? theme.surface : CDColor.brandSoft,
                    in: DesignSystem.Radius.shape(10)
                )
            VStack(alignment: .leading, spacing: 4) {
                Text(choice.name).textRole(.headline, emphasized: true)
                Text(choice.summary)
                    .textRole(.footnote)
                    .foregroundStyle(theme.labelSecondary)
                if let slots = choice.slots {
                    Text(slots)
                        .textRole(.footnote, emphasized: true)
                        .foregroundStyle(choice.isFull ? theme.labelSecondary : theme.accent)
                }
            }
            .multilineTextAlignment(.leading)
        }
    }

    @ViewBuilder private var checkBadge: some View {
        if isSelected {
            DSIcon(.check, role: .caption1)
                .foregroundStyle(theme.onAccent)
                .frame(width: 22, height: 22)
                .background(theme.accent, in: Circle())
                .padding(10)
        }
    }
}

// MARK: - Details

struct RegistrationDetailsStep: View {
    @Bindable var viewModel: RegistrationViewModel
    /// The field being typed in, so the sheet can scroll it into view.
    @Binding var focusedFieldID: String?

    @FocusState private var mobileFocused: Bool
    @FocusState private var messengerFocused: Bool
    @FocusState private var emergencyNameFocused: Bool
    @FocusState private var emergencyMobileFocused: Bool
    @FocusState private var notesFocused: Bool

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            RegistrationHeading("How the coordinators reach you")
            DSTextField(
                String(localized: "Your mobile number"),
                placeholder: "0917 123 4567",
                text: $viewModel.form.mobile,
                isFocused: $mobileFocused,
                helperMessage: String(
                    localized: "The coordinators text trip updates to this number."
                ),
                errorMessage: viewModel.errors[.mobile],
                keyboardType: .phonePad,
                textContentType: .telephoneNumber
            )
            .id(RegistrationView.id(.mobile))
            DSTextField(
                String(localized: "Your name on Messenger (optional)"),
                text: $viewModel.form.messengerName,
                isFocused: $messengerFocused,
                helperMessage: String(
                    localized: "So a coordinator can add you to the trip group chat."
                ),
                autocapitalization: .words,
                autocorrectionDisabled: true
            )
            .id(Self.messengerID)
            VStack(alignment: .leading, spacing: 12) {
                Text("If something happens").textRole(.headline, emphasized: true)
                DSTextField(
                    String(localized: "Who should we call?"),
                    text: $viewModel.form.emergencyName,
                    isFocused: $emergencyNameFocused,
                    errorMessage: viewModel.errors[.emergencyName],
                    textContentType: .name,
                    autocapitalization: .words
                )
                .id(RegistrationView.id(.emergencyName))
                DSTextField(
                    String(localized: "Their mobile number"),
                    placeholder: "0917 123 4567",
                    text: $viewModel.form.emergencyMobile,
                    isFocused: $emergencyMobileFocused,
                    errorMessage: viewModel.errors[.emergencyMobile],
                    keyboardType: .phonePad
                )
                .id(RegistrationView.id(.emergencyMobile))
            }
            .padding(14)
            .background(theme.surface, in: DesignSystem.Radius.shape(16))
            .overlay { DesignSystem.Radius.shape(16).strokeBorder(theme.border, lineWidth: 1) }
            // Medical notes: no autocorrect, so the keyboard never learns them.
            DSTextField(
                String(localized: "Anything the coordinators should know? (optional)"),
                placeholder: String(localized: "Allergies, medicine, a fear of boats"),
                text: $viewModel.form.notes,
                isFocused: $notesFocused,
                helperMessage: String(localized: "Only the trip coordinators see this."),
                autocorrectionDisabled: true
            )
            .id(Self.notesID)
            if case let .failed(message) = viewModel.sendState {
                RegistrationError(message)
                    .id(RegistrationView.sendError)
            }
        }
        .onChange(of: focusedID) { focusedFieldID = focusedID }
    }

    private static let messengerID = "field-messenger"
    private static let notesID = "field-notes"

    /// The scroll id of the field with the keyboard, or `nil` when none has it.
    private var focusedID: String? {
        if mobileFocused {
            return RegistrationView.id(.mobile)
        }
        if messengerFocused {
            return Self.messengerID
        }
        if emergencyNameFocused {
            return RegistrationView.id(.emergencyName)
        }
        if emergencyMobileFocused {
            return RegistrationView.id(.emergencyMobile)
        }
        return notesFocused ? Self.notesID : nil
    }
}

// MARK: - The last slot taken

struct RegistrationLastSlotStep: View {
    let viewModel: RegistrationViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            RegistrationHeading(
                "Sorry, the last slot was just taken",
                subtitle: """
                Someone joined a moment before you. \
                Join the waiting list and we'll text you if a slot opens.
                """
            )
            Button("Join the waiting list") {
                Task { await viewModel.joinWaitingList() }
            }
            .buttonStyle(.ds(.primary, isLoading: viewModel.sendState == .sending))
        }
    }
}

// MARK: - Shared pieces

struct RegistrationHeading: View {
    private let title: LocalizedStringKey
    private let subtitle: LocalizedStringKey?

    @Environment(\.theme) private var theme

    init(_ title: LocalizedStringKey, subtitle: LocalizedStringKey? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .textRole(.title2, emphasized: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .textRole(.callout)
                    .foregroundStyle(theme.labelSecondary)
            }
        }
    }
}

extension View {
    /// A text link in the accent colour, like "Forgot your password?" on sign-in.
    func registrationLink() -> some View {
        modifier(RegistrationLink())
    }
}

private struct RegistrationLink: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        content
            .textRole(.subheadline, emphasized: true)
            .foregroundStyle(theme.accent)
            .frame(minHeight: DesignSystem.minTapTarget)
    }
}

struct RegistrationError: View {
    private let message: String

    @Environment(\.theme) private var theme

    init(_ message: String) {
        self.message = message
    }

    var body: some View {
        Text(message)
            .textRole(.footnote, emphasized: true)
            .foregroundStyle(theme.destructive)
    }
}

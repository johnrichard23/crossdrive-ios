import DesignSystem
import SwiftUI

/// "Reset your password": ask for the link, then "Check your email" once it is sent.
struct EntryResetStep: View {
    @Bindable var viewModel: EntryViewModel
    let onCancel: () -> Void
    /// The step's full height, so the sheet can fit it.
    var onHeight: ((CGFloat) -> Void)?

    @FocusState private var emailFocused: Bool
    @State private var emailShakes = 0
    @State private var resentNote = false
    @State private var mailMissing = false

    @Environment(\.theme) private var theme
    @Environment(\.isOnline) private var isOnline
    @Environment(\.openURL) private var openURL

    var body: some View {
        EntryScaffold(
            back: "Sign in",
            focusedID: emailFocused ? "email" : nil,
            onHeight: onHeight,
            onCancel: onCancel
        ) {
            if viewModel.resetSent {
                sentContent
            } else {
                formContent
            }
        }
        .dsHaptic(.error, trigger: viewModel.failureCount)
    }

    // MARK: Ask for the link

    @ViewBuilder private var formContent: some View {
        EntryHeading(
            title: "Reset your password",
            message: Text(
                "Enter the email you signed up with. We'll send you a link to set a new password."
            )
        )
        .padding(.top, 8)
        DSTextField(
            "Email",
            text: $viewModel.email,
            isFocused: $emailFocused,
            errorMessage: viewModel.emailError,
            keyboardType: .emailAddress,
            textContentType: .username,
            autocapitalization: .never,
            autocorrectionDisabled: true
        )
        .submitLabel(.send)
        .onSubmit(submit)
        .errorShake(trigger: emailShakes)
        .id("email")
        .padding(.top, 20)
        if let message = viewModel.formError {
            EntryStatusLine(systemImage: "exclamationmark.circle", text: message, isError: true)
                .padding(.top, 14)
        }
        Button(viewModel.isSubmitting ? "Sending…" : "Send the reset link", action: submit)
            .buttonStyle(.ds(.primary, isLoading: viewModel.isSubmitting))
            .disabled(!isOnline)
            .padding(.top, 22)
        Text("No email after a few minutes? Check your spam folder.")
            .textRole(.footnote)
            .foregroundStyle(theme.labelSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
    }

    // MARK: Link sent

    /// The sentence with the email in bold.
    private var sentMessage: AttributedString {
        var text = AttributedString(viewModel.resetSentMessage)
        if let range = text.range(of: viewModel.trimmedEmail) {
            text[range].inlinePresentationIntent = .stronglyEmphasized
            text[range].foregroundColor = theme.labelPrimary
        }
        return text
    }

    /// Same shape as the sign-up "Check your email" step. The wording still doesn't
    /// say whether the account exists.
    @ViewBuilder private var sentContent: some View {
        EntryHeading(title: "Check your email", message: Text(sentMessage))
        if let message = viewModel.formError {
            EntryStatusLine(systemImage: "exclamationmark.circle", text: message, isError: true)
                .padding(.top, 14)
        } else if resentNote {
            EntryStatusLine(systemImage: "checkmark.circle", text: "Sent again.")
                .padding(.top, 14)
        }
        if mailMissing {
            EntryStatusLine(
                systemImage: "exclamationmark.circle",
                text: "Open your email app to find the link.",
                isError: true
            )
            .padding(.top, 14)
        }
        Button("Open Mail") {
            if let url = URL(string: "message://") {
                openURL(url) { mailMissing = !$0 }
            }
        }
        .buttonStyle(.ds(.primary))
        .padding(.top, 22)
        Button("Send the link again", action: submit)
            .buttonStyle(.ds(.secondary, isLoading: viewModel.isSubmitting))
            .disabled(!isOnline)
            .padding(.top, 12)
        Text("No email after a few minutes? Check your spam folder.")
            .textRole(.footnote)
            .foregroundStyle(theme.labelSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
    }

    private func submit() {
        Task {
            let wasSent = viewModel.resetSent
            resentNote = false
            if await viewModel.sendResetLinkTapped() == .email {
                emailFocused = true
                emailShakes += 1
            }
            resentNote = wasSent && viewModel.formError == nil
        }
    }
}

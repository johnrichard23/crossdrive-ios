import DesignSystem
import SwiftUI

/// Shown over Home once the account is deleted and the phone is cleared
/// (board ST14, "Account deleted").
struct AccountDeletedView: View {
    let onDone: () -> Void

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 10) {
            Text("Your account is deleted.")
                .textRole(.title2, emphasized: true)
                .foregroundStyle(theme.labelPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("You're signed out. You can keep using the app as a guest.")
                .textRole(.body)
                .foregroundStyle(theme.labelSecondary)
            Button("Go to Home", action: onDone)
                .buttonStyle(.ds(.outline, size: .regular, expandsWidth: false))
                .padding(.top, 14)
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.background)
    }
}

#Preview {
    AccountDeletedView {}
        .theme(.crossdrive)
}

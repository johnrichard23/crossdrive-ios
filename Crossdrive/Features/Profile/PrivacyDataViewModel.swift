import DataLayer
import Foundation
import Observation

/// Privacy and data (board S29): asking the team for a copy of your data, and
/// deleting your account in the app.
@Observable @MainActor
final class PrivacyDataViewModel {
    private(set) var isDeleting = false
    private(set) var deleteFailed = false

    private let delete: @MainActor () async throws -> Void

    /// `deleteAccount` deletes on the server and signs out; it throws if the
    /// server refused.
    init(deleteAccount: @escaping @MainActor () async throws -> Void) {
        delete = deleteAccount
    }

    /// Runs once the user has confirmed. A second tap while it runs does nothing.
    func deleteAccount() async {
        guard !isDeleting else { return }
        isDeleting = true
        deleteFailed = false
        defer { isDeleting = false }
        do {
            try await delete()
        } catch NetworkError.unauthorized {
            // The session ended by itself and the app is signing out; an error here would mislead.
        } catch {
            deleteFailed = true
        }
    }

    /// A new email to the team asking for a copy of your data.
    /// shortcut: the team sends the copy by hand; swap for an in-app export once
    /// the backend has `GET me/export`.
    static func dataRequestURL(to address: String?) -> URL? {
        guard let address, let mailto = ContactLegalView.mailto(address),
              var parts = URLComponents(url: mailto, resolvingAgainstBaseURL: false)
        else { return nil }
        parts.queryItems = [URLQueryItem(name: "subject", value: "Data request")]
        return parts.url
    }
}

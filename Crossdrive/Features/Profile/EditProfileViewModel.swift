import DataLayer
import Foundation
import Observation

/// Edit profile (board S26, states ST13): loads the person's details, keeps
/// what they type as a draft, and saves it on Done.
@Observable @MainActor
final class EditProfileViewModel {
    private(set) var state: LoadState<MemberProfile> = .loading
    /// What the fields show and edit. Starts as the loaded profile.
    var draft = MemberProfile(
        name: "",
        mobile: "",
        email: "",
        emergencyName: "",
        emergencyMobile: ""
    )
    private(set) var isSaving = false
    private(set) var saveFailed = false
    /// Errors show only after the first Done, then follow the typing.
    private var hasTriedSaving = false
    /// Only the latest load may fill the form.
    private var loadToken = 0

    private let fetch: @MainActor () async throws -> MemberProfile
    private let update: @MainActor (MemberProfile) async throws -> Void
    private let onSaved: @MainActor (MemberProfile) async -> Void

    init(
        fetch: @escaping @MainActor () async throws -> MemberProfile,
        update: @escaping @MainActor (MemberProfile) async throws -> Void,
        onSaved: @escaping @MainActor (MemberProfile) async -> Void
    ) {
        self.fetch = fetch
        self.update = update
        self.onSaved = onSaved
    }

    /// Added spaces or a reformatted number don't count as a change.
    var hasChanges: Bool {
        state.value.map { $0.normalized != draft.normalized } ?? false
    }

    var errors: [MemberProfile.Field: String] {
        hasTriedSaving ? draft.errors : [:]
    }

    /// The first field with a problem, top to bottom, to move the cursor to.
    var firstErrorField: MemberProfile.Field? {
        MemberProfile.Field.allCases.first { errors[$0] != nil }
    }

    func load() async {
        loadToken += 1
        let token = loadToken
        state = .loading
        do {
            let profile = try await fetch()
            guard token == loadToken else { return }
            draft = profile
            state = .loaded(profile)
        } catch {
            guard token == loadToken else { return }
            state = error.isOffline ? .offline : .failed(error.userMessage)
        }
    }

    /// `true` once the server kept the changes, so the sheet can close. A
    /// second tap while it saves does nothing.
    func save() async -> Bool {
        guard !isSaving, hasChanges else { return false }
        hasTriedSaving = true
        guard draft.errors.isEmpty else { return false }
        isSaving = true
        saveFailed = false
        defer { isSaving = false }
        // The fields stay editable while it saves: report what was sent.
        let sent = draft
        do {
            try await update(sent)
        } catch NetworkError.unauthorized {
            // The session ended by itself and the app is signing out.
            return false
        } catch {
            saveFailed = true
            return false
        }
        await onSaved(sent)
        return true
    }
}

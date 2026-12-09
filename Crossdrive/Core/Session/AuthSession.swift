/// How the app knows who the user is.
///
/// One implementation per way of signing in: `NoAuthSession` (no accounts),
/// `TokenAuthSession` (access and refresh tokens from a REST API), a fake for
/// previews and tests, and whatever a project adds (a hosted web sign-in, a
/// vendor SDK).
protocol AuthSession: Sendable {
    /// Every change of who is signed in, including ones the app didn't ask for
    /// (a refresh token the server rejected). One consumer: the coordinator.
    var stateUpdates: AsyncStream<SessionState> { get }

    /// The session left over from a previous launch. Must not wait on the
    /// network: offline with stored credentials counts as signed in.
    func restore() async -> SessionState

    /// The current access token, or `nil` when signed out.
    func accessToken() async -> String?

    /// Renews the access token. `true` if it was renewed. Rejected
    /// credentials end the session; being offline does not.
    func refreshTokens() async -> Bool

    /// Renews the access token if it is about to expire. Does nothing when
    /// the expiry isn't known.
    func refreshIfNeeded() async

    func signIn(_ credentials: Credentials) async throws -> AppUser

    /// Signs in with what a provider (Facebook) returned.
    func signIn(with credential: SocialCredential) async throws -> AppUser

    /// Ends the session and removes everything stored for it. Never throws:
    /// being offline must not keep someone signed in.
    func signOut() async

    /// Asks the server to delete the account and everything it holds. Throws
    /// if the server didn't confirm it. Leaves the session as it is: the
    /// caller signs out after, so one routine clears the phone.
    func deleteAccount() async throws

    /// Keeps a changed user (a new name from Edit profile) for the next launch.
    /// Announces nothing: the caller already shows the change.
    func updateUser(_ user: AppUser) async
}

extension AuthSession {
    func refreshIfNeeded() async {}

    func updateUser(_: AppUser) async {}
}

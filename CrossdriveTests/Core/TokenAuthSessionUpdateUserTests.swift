@testable import Crossdrive
import DataLayer
import XCTest

private let signInReply = #"""
{"accessToken": "a1", "refreshToken": "r1", "expiresIn": 3600, "user": {"id": "u1", "name": "Dana"}}
"""#
private let credentials = Credentials(email: "dana@example.com", password: "secret")

/// Edit profile keeps a new name in the stored session.
final class TokenAuthSessionUpdateUserTests: XCTestCase {
    private let secrets = InMemorySecretStore()

    func testUpdateUser_WhenSignedIn_ShouldKeepTheNewNameAfterARelaunch() async throws {
        // Arrange
        let session = makeSession()
        _ = try await session.signIn(credentials)

        // Act
        await session.updateUser(AppUser(id: "u1", name: "Dana Cruz"))

        // Assert
        let restored = await makeSession().restore()
        XCTAssertEqual(restored, .signedIn(AppUser(id: "u1", name: "Dana Cruz")))
    }

    func testUpdateUser_WhenTheUserIsSomeoneElse_ShouldChangeNothing() async throws {
        // Arrange
        let session = makeSession()
        _ = try await session.signIn(credentials)

        // Act
        await session.updateUser(AppUser(id: "other", name: "Someone"))

        // Assert
        let restored = await makeSession().restore()
        XCTAssertEqual(restored, .signedIn(AppUser(id: "u1", name: "Dana")))
    }

    func testUpdateUser_WhenSignedOutWhileItSaves_ShouldStaySignedOut() async throws {
        // Arrange
        let slowSecrets = SlowSecretStore()
        let session = makeSession(secrets: slowSecrets)
        _ = try await session.signIn(credentials)
        await slowSecrets.holdNextWrite()
        let update = Task { await session.updateUser(AppUser(id: "u1", name: "Dana Cruz")) }
        while await !slowSecrets.isHolding {
            await Task.yield()
        }

        // Act
        await session.signOut()
        await slowSecrets.release()
        await update.value

        // Assert
        let restored = await makeSession(secrets: slowSecrets).restore()
        XCTAssertEqual(restored, .signedOut)
    }

    private func makeSession(secrets: (any SecretStore)? = nil) -> TokenAuthSession {
        TokenAuthSession(
            client: StubHTTPClient { _ in .json(signInReply) },
            secrets: secrets ?? self.secrets
        )
    }
}

/// Holds one write until released, so a test can run other work in the gap.
private actor SlowSecretStore: SecretStore {
    private var values: [String: Data] = [:]
    private var holdsNext = false
    private var held: CheckedContinuation<Void, Never>?

    var isHolding: Bool {
        held != nil
    }

    func holdNextWrite() {
        holdsNext = true
    }

    func release() {
        held?.resume()
        held = nil
    }

    func secret(for key: String) -> Data? {
        values[key]
    }

    func setSecret(_ secret: Data?, for key: String) async {
        if holdsNext {
            holdsNext = false
            await withCheckedContinuation { held = $0 }
        }
        values[key] = secret
    }
}

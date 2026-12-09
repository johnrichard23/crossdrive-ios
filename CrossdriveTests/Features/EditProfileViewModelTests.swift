@testable import Crossdrive
import DataLayer
import XCTest

private let joy = MemberProfile(
    name: "Joy Bañares",
    mobile: "09175550142",
    email: "joy@example.com",
    emergencyName: "Liza Bañares",
    emergencyMobile: "09175550198"
)

@MainActor
final class EditProfileViewModelTests: XCTestCase {
    func testLoad_WhenTheServerAnswers_ShouldFillTheFieldsWithNothingChanged() async {
        // Arrange
        let model = makeModel()

        // Act
        await model.load()

        // Assert
        XCTAssertEqual(model.state, .loaded(joy))
        XCTAssertEqual(model.draft, joy)
        XCTAssertFalse(model.hasChanges)
    }

    func testLoad_WhenOffline_ShouldShowTheOfflineState() async {
        // Arrange
        let model = makeModel(fetch: { throw NetworkError.noConnection })

        // Act
        await model.load()

        // Assert
        XCTAssertEqual(model.state, .offline)
    }

    func testSave_WhenNothingChanged_ShouldNotCallTheServer() async {
        // Arrange
        var calls = 0
        let model = makeModel(update: { _ in calls += 1 })
        await model.load()

        // Act
        let saved = await model.save()

        // Assert
        XCTAssertFalse(saved)
        XCTAssertEqual(calls, 0)
    }

    func testSave_WhenTheMobileIsTooShort_ShouldShowTheErrorAndNotSend() async {
        // Arrange
        var calls = 0
        let model = makeModel(update: { _ in calls += 1 })
        await model.load()
        model.draft.mobile = "0917555"

        // Act
        let saved = await model.save()

        // Assert
        XCTAssertFalse(saved)
        XCTAssertEqual(calls, 0)
        XCTAssertNotNil(model.errors[.mobile])
        XCTAssertEqual(model.firstErrorField, .mobile)
    }

    func testSave_WhenTheServerAccepts_ShouldSendTheDraftAndReportIt() async {
        // Arrange
        var sent: MemberProfile?
        var reported: MemberProfile?
        let model = makeModel(update: { sent = $0 }, onSaved: { reported = $0 })
        await model.load()
        model.draft.name = "Joy Cruz"

        // Act
        let saved = await model.save()

        // Assert
        XCTAssertTrue(saved)
        XCTAssertEqual(sent?.name, "Joy Cruz")
        XCTAssertEqual(reported?.name, "Joy Cruz")
        XCTAssertFalse(model.saveFailed)
    }

    func testSave_WhenTheServerFails_ShouldShowTheErrorAndKeepTheDraft() async {
        // Arrange
        let model = makeModel(update: { _ in throw NetworkError.noConnection })
        await model.load()
        model.draft.name = "Joy Cruz"

        // Act
        let saved = await model.save()

        // Assert
        XCTAssertFalse(saved)
        XCTAssertTrue(model.saveFailed)
        XCTAssertEqual(model.draft.name, "Joy Cruz")
        XCTAssertFalse(model.isSaving)
    }

    func testSave_WhenTappedTwiceQuickly_ShouldSendOnce() async {
        // Arrange
        var calls = 0
        let model = makeModel(update: { _ in
            calls += 1
            await Task.yield()
        })
        await model.load()
        model.draft.name = "Joy Cruz"

        // Act
        async let first = model.save()
        async let second = model.save()
        _ = await (first, second)

        // Assert
        XCTAssertEqual(calls, 1)
    }

    func testSave_WhenTypingWhileItSaves_ShouldReportWhatWasSent() async {
        // Arrange
        var model: EditProfileViewModel?
        var reported: MemberProfile?
        model = makeModel(
            update: { _ in model?.draft.name = "Joy Cruzx" },
            onSaved: { reported = $0 }
        )
        await model?.load()
        model?.draft.name = "Joy Cruz"

        // Act
        _ = await model?.save()

        // Assert
        XCTAssertEqual(reported?.name, "Joy Cruz")
    }

    func testHasChanges_WhenOnlySpacesWereAdded_ShouldBeFalse() async {
        // Arrange
        let model = makeModel()
        await model.load()

        // Act
        model.draft.name = "Joy Bañares "
        model.draft.mobile = " 0917 555 0142"

        // Assert
        XCTAssertFalse(model.hasChanges)
    }

    func testLoad_WhenAnOlderLoadFinishesLast_ShouldKeepTheNewerResult() async {
        // Arrange
        var calls = 0
        var firstCall: CheckedContinuation<Void, Never>?
        let model = makeModel(fetch: {
            calls += 1
            if calls == 1 {
                await withCheckedContinuation { firstCall = $0 }
                throw NetworkError.noConnection
            }
            return joy
        })
        let older = Task { await model.load() }
        while firstCall == nil {
            await Task.yield()
        }

        // Act
        await model.load()
        firstCall?.resume()
        await older.value

        // Assert
        XCTAssertEqual(model.state, .loaded(joy))
    }

    // MARK: - Helpers

    private func makeModel(
        fetch: @escaping @MainActor () async throws -> MemberProfile = { joy },
        update: @escaping @MainActor (MemberProfile) async throws -> Void = { _ in },
        onSaved: @escaping @MainActor (MemberProfile) async -> Void = { _ in }
    ) -> EditProfileViewModel {
        EditProfileViewModel(fetch: fetch, update: update, onSaved: onSaved)
    }
}

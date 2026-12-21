@testable import Crossdrive
import DataLayer
import SwiftUI
import XCTest

@MainActor
final class RegistrationViewModelTests: XCTestCase {
    func testContinue_WhenTheRoleStepHasNoChoice_ShouldStayAndShowTheError() async {
        // Arrange
        let (viewModel, _) = await makeViewModel()

        // Act
        await viewModel.continueTapped()

        // Assert
        XCTAssertEqual(viewModel.step, .role)
        XCTAssertNotNil(viewModel.errors[.role])
    }

    func testContinue_WhenTappedTwiceWithAMistake_ShouldPointAtTheFirstMistakeEachTime() async {
        // Arrange
        let (viewModel, _) = await makeViewModel()

        // Act
        await viewModel.continueTapped()
        await viewModel.continueTapped()

        // Assert
        XCTAssertEqual(viewModel.failedAttempts, 2)
        XCTAssertEqual(viewModel.firstError, .role)
    }

    func testChoose_WhenTheTeamIsFull_ShouldNotPickIt() async {
        // Arrange
        let (viewModel, _) = await makeViewModel()

        // Act
        viewModel.choose(.team("logistics"))

        // Assert
        XCTAssertNil(viewModel.form.role)
    }

    func testRegister_WhenEveryStepIsFilledIn_ShouldSendOnceAndReachDone() async throws {
        // Arrange
        let (viewModel, client) = await makeViewModel()

        // Act
        try await fillAndRegister(viewModel)

        // Assert
        XCTAssertEqual(viewModel.step, .done)
        XCTAssertEqual(viewModel.result?.status, .pending)
        XCTAssertEqual(viewModel.result?.reference, "CD-0187")
        let sent = client.requests.filter { $0.method == .post }
        XCTAssertEqual(sent.count, 1)
        let body = try XCTUnwrap(sent.first?.body
            .flatMap { try JSONSerialization.jsonObject(with: $0) as? [String: Any] })
        XCTAssertEqual(body["phone"] as? String, "09175550142")
        XCTAssertEqual(body["role"] as? String, "film")
    }

    func testRegister_WhenSubmitIsTappedTwice_ShouldMakeOneRegistration() async throws {
        // Arrange
        let gate = Gate()
        let (viewModel, client) = await makeViewModel { endpoint in
            if endpoint.method == .post {
                await gate.wait()
            }
            return try await SampleStub.handle(endpoint)
        }
        try await fillToDetails(viewModel)

        // Act
        let first = Task { await viewModel.continueTapped() }
        while viewModel.sendState != .sending {
            await Task.yield()
        }
        await viewModel.continueTapped()
        await gate.open()
        await first.value

        // Assert
        XCTAssertEqual(client.requests.filter { $0.method == .post }.count, 1)
        XCTAssertEqual(viewModel.step, .done)
    }

    func testRegister_WhenOffline_ShouldKeepEverythingTypedAndRetryWithTheSameKey() async throws {
        // Arrange
        let attempts = Counter()
        let (viewModel, client) = await makeViewModel { endpoint in
            if endpoint.method == .post, attempts.next() == 1 {
                throw NetworkError.noConnection
            }
            return try await SampleStub.handle(endpoint)
        }
        try await fillToDetails(viewModel)
        let typed = viewModel.form

        // Act
        await viewModel.continueTapped()
        let afterFailure = viewModel.sendState
        await viewModel.continueTapped()

        // Assert
        guard case .failed = afterFailure
        else { return XCTFail("expected a failed send, got \(afterFailure)") }
        XCTAssertEqual(viewModel.form, typed)
        XCTAssertEqual(viewModel.step, .done)
        let keys = client.requests.filter { $0.method == .post }
            .map { $0.headers["Idempotency-Key"] }
        XCTAssertEqual(keys.count, 2)
        XCTAssertEqual(keys.first, keys.last, "a retry must not register twice")
    }

    func testRegister_WhenTheLastSlotIsTaken_ShouldOfferTheWaitingListAndJoinIt() async throws {
        // Arrange
        let (viewModel, client) = await makeViewModel(id: "behia-lastslot")
        try await fillToDetails(viewModel)

        // Act
        await viewModel.continueTapped()
        let afterTaken = viewModel.sendState
        await viewModel.joinWaitingList()

        // Assert
        XCTAssertEqual(afterTaken, .lastSlotTaken)
        XCTAssertEqual(viewModel.result?.status, .waitlisted)
        let keys = client.requests.filter { $0.method == .post }
            .map { $0.headers["Idempotency-Key"] }
        XCTAssertNotEqual(keys.first, keys.last, "joining the waiting list is a new request")
    }

    func testBack_WhenTheLastSlotWasTaken_ShouldClearItSoTheStepCanContinue() async throws {
        // Arrange
        let (viewModel, _) = await makeViewModel(id: "behia-lastslot")
        try await fillToDetails(viewModel)
        await viewModel.continueTapped()

        // Act
        viewModel.back()

        // Assert
        XCTAssertEqual(
            viewModel.step,
            .details,
            "back from the last-slot screen shows the form again"
        )
        XCTAssertEqual(viewModel.sendState, .idle)
    }

    func testBack_WhenTheLastSlotWasTakenOnACamp_ShouldReturnToDetails() async {
        // Arrange
        let (viewModel, _) = await makeViewModel(id: "camp-feb") { endpoint in
            if endpoint.method == .post {
                return .json(#"{"message": "Full"}"#, status: 409)
            }
            return try await SampleStub.handle(endpoint)
        }
        fillDetails(viewModel)
        await viewModel.continueTapped()
        let previous = viewModel.previousStep

        // Act
        viewModel.back()

        // Assert
        XCTAssertEqual(previous, .details)
        XCTAssertEqual(viewModel.step, .details)
        XCTAssertEqual(viewModel.sendState, .idle)
    }

    func testPayViewModel_WhenAskedTwice_ShouldBeTheSameOneSoSentIsKept() async throws {
        // Arrange
        let (viewModel, _) = await makeViewModel()
        try await fillAndRegister(viewModel)

        // Act
        let first = viewModel.payViewModel()
        let second = viewModel.payViewModel()

        // Assert
        XCTAssertNotNil(first)
        XCTAssertTrue(first === second)
    }

    func testRegistrationSheet_WhenPresentedThenDismissed_ShouldFreeBothViewModels() async throws {
        // Arrange: a window to present on, as the app does over Trip detail.
        let window = try makeWindow()
        weak var weakRegistration: RegistrationViewModel?
        weak var weakPay: PayTripViewModel?

        // Act: present the sheet at its Done step, push Pay on top, then dismiss it.
        do {
            let (viewModel, _) = await makeViewModel()
            try await fillAndRegister(viewModel)
            let pay = try XCTUnwrap(viewModel.payViewModel())
            let sheet = UIHostingController(rootView: RegistrationView(viewModel: viewModel) { _ in
            }
            .theme(.crossdrive))
            let payScreen = UIHostingController(rootView: NavigationStack {
                PayTripView(viewModel: pay, onDone: {})
            }.theme(.crossdrive))
            try await present(sheet, on: XCTUnwrap(window.rootViewController))
            await present(payScreen, on: sheet)
            try await dismiss(XCTUnwrap(window.rootViewController))
            weakRegistration = viewModel
            weakPay = pay
        }
        for _ in 0 ..< 100 where weakRegistration != nil || weakPay != nil {
            await Task.yield()
        }

        // Assert
        XCTAssertNil(
            weakRegistration,
            "the registration sheet keeps its view model after it is dismissed"
        )
        XCTAssertNil(weakPay, "the pay screen keeps its view model after it is dismissed")
        window.isHidden = true
    }

    func testSteps_ForACamp_ShouldStartOnDetailsWithNoRole() async throws {
        // Arrange
        let (viewModel, client) = await makeViewModel(id: "camp-feb")

        // Act
        fillDetails(viewModel)
        await viewModel.continueTapped()

        // Assert
        XCTAssertEqual(viewModel.steps, [.details, .done])
        XCTAssertEqual(viewModel.step, .done)
        let body = try XCTUnwrap(client.requests.last?.body.flatMap {
            try JSONSerialization.jsonObject(with: $0) as? [String: Any]
        })
        XCTAssertNil(body["role"])
    }

    func testRegister_WhenAlreadyRegistered_ShouldShowTheServersWords() async throws {
        // Arrange
        let (viewModel, _) = await makeViewModel { endpoint in
            if endpoint.method == .post {
                return .json(
                    #"{"message": "You're already registered for this trip."}"#,
                    status: 400
                )
            }
            return try await SampleStub.handle(endpoint)
        }
        try await fillToDetails(viewModel)

        // Act
        await viewModel.continueTapped()

        // Assert
        guard case let .failed(message) = viewModel.sendState
        else { return XCTFail("expected a failed send, got \(viewModel.sendState)") }
        XCTAssertTrue(message.hasPrefix("You're already registered for this trip."))
        XCTAssertEqual(viewModel.step, .details)
    }

    func testRegister_WhenSent_ShouldNotSendWaiverOrGuardianFields() async throws {
        // Arrange
        let (viewModel, client) = await makeViewModel()
        try await fillToDetails(viewModel)

        // Act
        await viewModel.continueTapped()

        // Assert
        let body = try XCTUnwrap(client.requests.last?.body.flatMap {
            try JSONSerialization.jsonObject(with: $0) as? [String: Any]
        })
        for dropped in ["signature", "isMinor", "guardianName", "guardianPhone"] {
            XCTAssertNil(body[dropped], dropped)
        }
        XCTAssertEqual(viewModel.step, .done)
    }

    func testHasUnsavedChanges_WhenSomethingIsTypedAndBeforeRegistering_ShouldBeTrue() async {
        // Arrange
        let (viewModel, _) = await makeViewModel()

        // Act
        let before = viewModel.hasUnsavedChanges
        viewModel.form.mobile = "0917"

        // Assert
        XCTAssertFalse(before)
        XCTAssertTrue(viewModel.hasUnsavedChanges)
    }

    // MARK: - Helpers

    private func makeWindow() throws -> UIWindow {
        let scene = try XCTUnwrap(
            UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first,
            "the tests run inside the app, which has a window scene"
        )
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIViewController()
        window.makeKeyAndVisible()
        return window
    }

    private func present(_ controller: UIViewController, on presenter: UIViewController) async {
        await withCheckedContinuation { done in
            presenter.present(controller, animated: false) { done.resume() }
        }
    }

    func testDoneFacts_WhenATripSlotIsSaved_ShouldShowTheTicketAndAskToPay() async throws {
        // Arrange
        let (viewModel, _) = await makeViewModel()

        // Act
        try await fillAndRegister(viewModel)

        // Assert
        XCTAssertEqual(viewModel.doneTitle, "Your slot is saved")
        XCTAssertTrue(viewModel.asksToPay)
        XCTAssertEqual(viewModel.doneFacts.map(\.label), ["Dates", "Going to", "Your team", "Fee"])
        XCTAssertEqual(viewModel.stubFacts.map(\.label), ["Pay by", "Payment code"])
        XCTAssertEqual(viewModel.stubFacts.last?.value, "CD-0187")
    }

    func testStubFacts_WhenWaitlisted_ShouldNotAskToPay() async {
        // Arrange
        let (viewModel, _) = await makeViewModel(id: "behia-full")
        viewModel.choose(.team("film"))
        await viewModel.continueTapped()
        fillDetails(viewModel)

        // Act
        await viewModel.continueTapped()

        // Assert
        XCTAssertEqual(viewModel.doneTitle, "You're on the waiting list")
        XCTAssertFalse(viewModel.asksToPay)
        XCTAssertEqual(viewModel.stubFacts.map(\.label), ["Status", "If a slot opens"])
    }

    private func dismiss(_ presenter: UIViewController) async {
        await withCheckedContinuation { done in
            presenter.dismiss(animated: false) { done.resume() }
        }
    }

    private func makeViewModel(
        id: String = "behia",
        _ handler: @escaping @Sendable (Endpoint) async throws -> HTTPResponse = SampleStub.handle
    ) async -> (RegistrationViewModel, StubHTTPClient) {
        let client = StubHTTPClient(handler)
        let api = EventsAPI(client: client)
        let detail = try? await EventsAPI(client: StubHTTPClient(SampleStub.handle)).event(id: id)
        let viewModel = RegistrationViewModel(
            detail: detail ?? Self.missing,
            api: api,
            imageLoader: FakeImageLoader()
        )
        return (viewModel, client)
    }

    private static let missing = EventDetail(
        event: Event.placeholders[0], summary: "", background: "", photoURLs: [], roles: [],
        covers: [], bringList: []
    )

    private func fillDetails(_ viewModel: RegistrationViewModel) {
        viewModel.form.mobile = "0917 555 0142"
        viewModel.form.emergencyName = "Liza Bañares"
        viewModel.form.emergencyMobile = "0917 555 0199"
    }

    private func fillToDetails(_ viewModel: RegistrationViewModel) async throws {
        viewModel.choose(.team("film"))
        await viewModel.continueTapped()
        fillDetails(viewModel)
        XCTAssertEqual(viewModel.step, .details)
    }

    private func fillAndRegister(_ viewModel: RegistrationViewModel) async throws {
        try await fillToDetails(viewModel)
        await viewModel.continueTapped()
    }
}

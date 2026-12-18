@testable import Crossdrive
import DataLayer
import UIKit
import XCTest

@MainActor
final class PayTripViewModelTests: XCTestCase {
    func testMarkSent_WhenNoReceiptIsAdded_ShouldSendNothing() async {
        // Arrange
        let (viewModel, client) = makeViewModel()

        // Act
        await viewModel.markSent()

        // Assert
        XCTAssertTrue(client.requests.isEmpty)
        XCTAssertEqual(viewModel.progress, .toPay)
        XCTAssertFalse(viewModel.canSend)
    }

    func testMarkSent_WhenAPhotoReceiptIsAdded_ShouldUploadItAsAJPEG() async throws {
        // Arrange
        let (viewModel, client) = makeViewModel()
        await viewModel.attachPhoto(Self.pngData)

        // Act
        await viewModel.markSent()

        // Assert
        let request = try XCTUnwrap(client.requests.last)
        XCTAssertEqual(request.method, .post)
        XCTAssertEqual(request.path, "me/registrations/r1/payment-sent")
        XCTAssertTrue(request.headers["Content-Type"]?
            .hasPrefix("multipart/form-data; boundary=") == true)
        // The JPEG bytes aren't text, so look for the part headers as bytes.
        let body = try XCTUnwrap(request.body)
        XCTAssertNotNil(body.range(of: Data(#"name="receipt"; filename="receipt.jpg""#.utf8)))
        XCTAssertNotNil(body.range(of: Data("Content-Type: image/jpeg".utf8)))
        XCTAssertEqual(viewModel.progress, .sent)
    }

    func testAttachPDF_WhenTheFileIsAPDF_ShouldKeepItsName() {
        // Arrange
        let (viewModel, _) = makeViewModel()

        // Act
        viewModel.attachPDF(Data("%PDF-1.7 receipt".utf8), fileName: "BPI-receipt.pdf")

        // Assert
        XCTAssertEqual(viewModel.receipt?.kind, .pdf)
        XCTAssertEqual(viewModel.receipt?.fileName, "BPI-receipt.pdf")
        XCTAssertTrue(viewModel.canSend)
    }

    func testAttachPDF_WhenTheFileIsNotAPDF_ShouldRejectIt() {
        // Arrange
        let (viewModel, _) = makeViewModel()

        // Act
        viewModel.attachPDF(Data("<html>".utf8), fileName: "receipt.pdf")

        // Assert
        XCTAssertNil(viewModel.receipt)
        XCTAssertNotNil(viewModel.toast)
    }

    func testAttachPDF_WhenTheFileIsTooLarge_ShouldRejectIt() {
        // Arrange
        let (viewModel, _) = makeViewModel()
        let large = Data("%PDF".utf8) + Data(count: PaymentReceipt.maxBytes)

        // Act
        viewModel.attachPDF(large, fileName: "big.pdf")

        // Assert
        XCTAssertNil(viewModel.receipt)
        XCTAssertNotNil(viewModel.toast)
    }

    func testAttachPhoto_WhenTheDataIsNotAnImage_ShouldRejectIt() async {
        // Arrange
        let (viewModel, _) = makeViewModel()

        // Act
        await viewModel.attachPhoto(Data("not an image".utf8))

        // Assert
        XCTAssertNil(viewModel.receipt)
        XCTAssertNotNil(viewModel.toast)
    }

    // MARK: - Helpers

    private static let pngData: Data = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
        .pngData { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }

    private func makeViewModel() -> (PayTripViewModel, StubHTTPClient) {
        let client = StubHTTPClient { _ in .json("{}") }
        let viewModel = PayTripViewModel(
            detail: EventDetail(
                event: Event.placeholders[0], summary: "", background: "", photoURLs: [],
                roles: [], covers: [], bringList: [],
                pay: EventPay(qrURL: nil, gcashNumber: nil)
            ),
            registration: RegistrationResult(id: "r1", status: .pending, reference: "CD-0187"),
            api: EventsAPI(client: client),
            imageLoader: FakeImageLoader()
        )
        return (viewModel, client)
    }
}

import DataLayer
import DesignSystem
import Observation
import UIKit

/// How to pay a trip's fee outside the app: CrossDrive's own
/// QR code and GCash number from the server, the amount and the message to
/// write. The person says when they sent it; a coordinator marks it paid.
@Observable @MainActor
final class PayTripViewModel {
    enum Progress: Equatable {
        case toPay
        case sent
        case paid
    }

    let detail: EventDetail
    let registration: RegistrationResult
    private(set) var progress: Progress
    /// The QR code, decoded at the size shown; `nil` until it has loaded.
    private(set) var qrImage: UIImage?
    private(set) var isLoadingQR: Bool
    private(set) var isSending = false
    /// The screenshot or PDF that proves the payment; needed before "I've sent it".
    private(set) var receipt: PaymentReceipt?
    /// A small picture of a screenshot receipt, for its row.
    private(set) var receiptPreview: UIImage?
    private(set) var isAddingReceipt = false
    var toast: DSToast?

    private let api: EventsAPI
    private let imageLoader: any ImageLoading

    init(
        detail: EventDetail,
        registration: RegistrationResult,
        api: EventsAPI,
        imageLoader: any ImageLoading
    ) {
        self.detail = detail
        self.registration = registration
        self.api = api
        self.imageLoader = imageLoader
        progress = detail.registration?.isPaid == true ? .paid : .toPay
        isLoadingQR = detail.pay?.qrURL != nil
    }

    /// Loads the QR code once, at the size the screen shows it.
    func loadQR(maxPixels: Int) async {
        guard qrImage == nil, let url = detail.pay?.qrURL else {
            isLoadingQR = false
            return
        }
        qrImage = await imageLoader.image(for: url, maxPixels: maxPixels)
        isLoadingQR = false
    }

    /// "I've sent it" can be tapped: a receipt is added and nothing is on its way.
    var canSend: Bool {
        receipt != nil && !isSending && !isAddingReceipt && progress == .toPay
    }

    /// A screenshot from Photos, re-saved off the main thread.
    func attachPhoto(_ data: Data) async {
        isAddingReceipt = true
        defer { isAddingReceipt = false }
        let photo = await Task.detached(priority: .userInitiated) {
            PaymentReceipt.photo(from: data)
        }.value
        guard let photo else {
            toast =
                .error(String(localized: "That picture didn't work. Choose another screenshot."))
            return
        }
        receipt = photo
        receiptPreview = ImageDownsampler.image(from: photo.data, maxPixels: Self.previewPixels)
    }

    /// A PDF from Files.
    func attachPDF(_ data: Data, fileName: String) {
        guard let pdf = PaymentReceipt.pdf(from: data, fileName: fileName) else {
            toast = .error(String(localized: "Choose a PDF smaller than 10 MB."))
            return
        }
        receipt = pdf
        receiptPreview = nil
    }

    /// A PDF chosen in Files. Files from outside the app open only while the
    /// security scope is held; a file over the limit is not read.
    func attachPDF(at url: URL) async {
        isAddingReceipt = true
        defer { isAddingReceipt = false }
        let data = await Task.detached(priority: .userInitiated) { Self.readPDF(at: url) }.value
        attachPDF(data ?? Data(), fileName: url.lastPathComponent)
    }

    /// The file's bytes, or `nil` when it is too large or its size is unknown.
    private nonisolated static func readPDF(at url: URL) -> Data? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer {
            if scoped {
                url.stopAccessingSecurityScopedResource()
            }
        }
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size <= PaymentReceipt.maxBytes
        else { return nil }
        return try? Data(contentsOf: url)
    }

    /// A file that couldn't be read at all.
    func receiptFailed() {
        toast = .error(String(localized: "That file didn't open. Try another one."))
    }

    /// The preview is 46 pt tall at up to 3x.
    private static let previewPixels = 138

    /// "I've sent it", with the receipt. A second tap while the first is out
    /// sends nothing more.
    func markSent() async {
        guard canSend, let receipt else { return }
        isSending = true
        defer { isSending = false }
        do {
            try await api.markPaymentSent(registrationID: registration.id, receipt: receipt)
            progress = .sent
        } catch {
            toast = .error(error.userMessage)
        }
    }

    /// After "I've sent it", the steps hide behind "Show how to pay again".
    private(set) var isShowingHowToPayAgain = false

    /// The QR code, amount and message are on screen.
    var showsHowToPay: Bool {
        progress == .toPay || isShowingHowToPayAgain
    }

    func showHowToPayAgain() {
        isShowingHowToPayAgain = true
    }
}

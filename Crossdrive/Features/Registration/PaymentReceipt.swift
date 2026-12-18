import Foundation
import UIKit

/// Proof of a trip payment: a screenshot or a PDF from GCash, Maya or a bank.
/// It is personal financial data: it goes only to CrossDrive's server, is never
/// logged and is not kept on the phone.
struct PaymentReceipt: Equatable, Sendable {
    enum Kind: Equatable, Sendable {
        case image
        case pdf
    }

    /// Larger files are refused before they are sent.
    static let maxBytes = 10 * 1024 * 1024
    /// Screenshots are re-saved at this longest side, which keeps them readable.
    private static let photoMaxPixels = 2400

    let kind: Kind
    let data: Data
    let fileName: String

    var mimeType: String {
        kind == .pdf ? "application/pdf" : "image/jpeg"
    }

    /// A screenshot, re-saved as a JPEG. Re-saving drops the photo's metadata,
    /// such as where it was taken. `nil` when the data is not an image.
    static func photo(from data: Data) -> PaymentReceipt? {
        guard let image = ImageDownsampler.image(from: data, maxPixels: photoMaxPixels),
              let jpeg = image.jpegData(compressionQuality: 0.8),
              jpeg.count <= maxBytes
        else { return nil }
        return PaymentReceipt(kind: .image, data: jpeg, fileName: "receipt.jpg")
    }

    /// A PDF, checked by its first bytes rather than its name.
    static func pdf(from data: Data, fileName: String) -> PaymentReceipt? {
        guard data.starts(with: Data("%PDF".utf8)), data.count <= maxBytes else { return nil }
        let name = fileName.isEmpty ? "receipt.pdf" : fileName
        return PaymentReceipt(kind: .pdf, data: data, fileName: name)
    }

    /// The form body that carries the file, in the `receipt` field.
    func multipartBody(boundary: String) -> Data {
        let safeName = fileName.replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "\r", with: "")
            .replacingOccurrences(of: "\n", with: "")
        var body = Data()
        body.append(Data("--\(boundary)\r\n".utf8))
        body.append(Data(
            "Content-Disposition: form-data; name=\"receipt\"; filename=\"\(safeName)\"\r\n".utf8
        ))
        body.append(Data("Content-Type: \(mimeType)\r\n\r\n".utf8))
        body.append(data)
        body.append(Data("\r\n--\(boundary)--\r\n".utf8))
        return body
    }
}

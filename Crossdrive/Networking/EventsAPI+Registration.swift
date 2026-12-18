import DataLayer
import Foundation

extension EventsAPI {
    /// `POST /events/{id}/registrations` (signed in): joins the trip or camp, or
    /// its waiting list. The same `idempotencyKey` on a retry after a timeout
    /// never registers twice. A 409 means the last slot was just taken.
    func register(
        eventID: Event.ID,
        form: RegistrationForm,
        waitlist: Bool,
        idempotencyKey: String
    ) async throws -> RegistrationResult {
        let reply: RegistrationReplyDTO = try await client.send(
            .post(
                "events/\(Self.pathSegment(eventID))/registrations",
                body: RegistrationBody(form: form, waitlist: waitlist),
                headers: ["Idempotency-Key": idempotencyKey]
            )
        )
        guard let id = reply.id, !id.isEmpty else { throw NetworkError.invalidResponse }
        return RegistrationResult(
            id: id,
            status: reply.status == "waitlisted" ? .waitlisted : .pending,
            reference: reply.reference.flatMap { $0.isEmpty ? nil : $0 }
        )
    }

    /// `POST /me/registrations/{id}/payment-sent` (signed in): the person says
    /// they sent the fee, with the receipt as a `multipart/form-data` file in
    /// the `receipt` field. A coordinator checks it and marks it paid; the app
    /// never takes or checks a payment.
    func markPaymentSent(registrationID: String, receipt: PaymentReceipt) async throws {
        let boundary = "CrossDrive-\(UUID().uuidString)"
        _ = try await client.send(
            Endpoint(
                path: "me/registrations/\(Self.pathSegment(registrationID))/payment-sent",
                method: .post,
                headers: ["Content-Type": "multipart/form-data; boundary=\(boundary)"],
                body: receipt.multipartBody(boundary: boundary),
                timeout: 60
            )
        )
    }
}

private struct RegistrationReplyDTO: Decodable {
    var id: String?
    var status: String?
    var reference: String?
}

/// Numbers go up as "09…" whatever the person typed; empty optional text is left out.
private struct RegistrationBody: Encodable {
    var role: String?
    var phone: String
    var messenger: String?
    var emergencyName: String
    var emergencyPhone: String
    var notes: String?
    var waitlist: Bool

    init(form: RegistrationForm, waitlist: Bool) {
        switch form.role {
        case .anywhere: role = "anywhere"
        case let .team(id): role = id
        case nil: role = nil
        }
        phone = PhilippineMobile.normalized(form.mobile) ?? form.mobile
        messenger = form.messengerName.nonEmpty
        emergencyName = form.emergencyName.trimmingCharacters(in: .whitespacesAndNewlines)
        emergencyPhone = PhilippineMobile.normalized(form.emergencyMobile) ?? form.emergencyMobile
        notes = form.notes.nonEmpty
        self.waitlist = waitlist
    }
}

private extension String {
    var nonEmpty: String? {
        let text = trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

import Foundation

/// The signed-in person's own details, as Edit profile (board S26) shows and
/// saves them. Trip leads see the mobile and the emergency contact.
struct MemberProfile: Equatable, Sendable {
    enum Field: Hashable, Sendable, CaseIterable {
        case name, mobile, emergencyName, emergencyMobile
    }

    var name: String
    var mobile: String
    /// Shown, not edited: a new email needs its own verification.
    var email: String
    var emergencyName: String
    var emergencyMobile: String

    /// The problems by field; empty means it can be saved. The mobile and the
    /// emergency contact may be left empty, but not half filled.
    var errors: [Field: String] {
        var errors: [Field: String] = [:]
        if name.trimmed.isEmpty {
            errors[.name] = String(localized: "Enter your name.")
        }
        if !mobile.trimmed.isEmpty {
            errors[.mobile] = PhilippineMobile.problem(with: mobile)
        }
        if !emergencyName.trimmed.isEmpty || !emergencyMobile.trimmed.isEmpty {
            if emergencyName.trimmed.isEmpty {
                errors[.emergencyName] = String(localized: "Enter who we should call.")
            }
            errors[.emergencyMobile] = PhilippineMobile.problem(with: emergencyMobile)
        }
        return errors
    }

    /// As the server keeps it: names trimmed, mobiles as "09…" (or as typed,
    /// trimmed, while not yet valid).
    var normalized: MemberProfile {
        func phone(_ text: String) -> String {
            PhilippineMobile.normalized(text) ?? text.trimmed
        }
        return MemberProfile(
            name: name.trimmed,
            mobile: phone(mobile),
            email: email,
            emergencyName: emergencyName.trimmed,
            emergencyMobile: phone(emergencyMobile)
        )
    }
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

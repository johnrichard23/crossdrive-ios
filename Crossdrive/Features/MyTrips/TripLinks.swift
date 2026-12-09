import Foundation

/// Links that leave the app: Apple Maps, the dialler, Messenger and
/// Joshua Project.
enum TripLinks {
    /// CrossDrive's Facebook page on Messenger.
    static let messenger = URL(string: "https://m.me/61555548324105")
    /// CrossDrive's Facebook page.
    static let facebook = URL(string: "https://www.facebook.com/profile.php?id=61555548324105")
    // shortcut: dummy team address and web pages until the real ones exist (the web
    // domain waits for v1.1); replace these three values, nothing else changes.
    static let contactEmail: String? = "hello@crossdrive.example"
    static let terms = URL(string: "https://crossdrive.example/terms")
    static let privacyPolicy = URL(string: "https://crossdrive.example/privacy")
    /// Joshua Project, credited wherever its people group data shows.
    static let joshuaProject = URL(string: "https://joshuaproject.net")

    /// Apple Maps over HTTPS; no location permission is needed to open it.
    static func maps(latitude: Double?, longitude: Double?, name: String) -> URL? {
        guard let latitude, let longitude else { return nil }
        var parts = URLComponents(string: "https://maps.apple.com/")
        parts?.queryItems = [
            URLQueryItem(name: "ll", value: "\(latitude),\(longitude)"),
            URLQueryItem(name: "q", value: name),
        ]
        return parts?.url
    }

    /// Only digits and a leading plus reach the dialler.
    static func call(_ phone: String?) -> URL? {
        guard let phone else { return nil }
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        guard !digits.isEmpty else { return nil }
        return URL(string: "tel:\(digits)")
    }
}

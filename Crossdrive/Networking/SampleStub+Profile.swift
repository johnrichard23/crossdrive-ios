import DataLayer
import Foundation

/// The canned replies for Edit profile.
extension SampleStub {
    /// `GET me`: the signed-in sample person.
    static let profileJSON = """
    {"name": "Sample User", "mobile": "09175550142", "email": "sample@crossdrive.example",
     "emergencyContact": {"name": "Liza Bañares", "mobile": "09175550198"}}
    """

    /// `GET me` answers the profile; `PATCH me` accepts any change.
    static func profileReply(for endpoint: Endpoint) -> HTTPResponse {
        endpoint.method == .patch ? .json("{}") : .json(profileJSON)
    }
}

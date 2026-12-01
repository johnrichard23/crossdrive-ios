import Foundation

/// The canned `GET /prayer` reply: today's trip item, a people group of the day
/// (as the server passes it on from Joshua Project) and three requests.
extension SampleStub {
    private static let nationSummary = """
    The Tausug are a Muslim people of the Sulu Archipelago in the southern Philippines, \
    known as the people of the current. Most live by fishing, trade and farming. \
    This text is a stand-in until the server sends Joshua Project's profile.
    """

    static var prayerFeedJSON: String {
        let day: TimeInterval = 86400
        let posted = { (daysAgo: Double) in
            Date.now.addingTimeInterval(-daysAgo * day).formatted(.iso8601)
        }
        return """
        {
          "today": {"id": "pray-behia-seas", "tag": "For the Behia trip", "prayedCount": 48,
                    "body": "Safe seas for the boat to Bagatao on Saturday morning."},
          "nation": {"id": "jp-tausug-today", "name": "Tausug", "country": "Philippines",
                     "population": 1300000, "percentEvangelical": 0.1,
                     "photoURL": "https://joshuaproject.net/assets/media/profiles/photos/p15394.jpg",
                     "photoLicensed": false, "photoCredit": "Joshua Project",
                     "readMoreURL": "https://joshuaproject.net/people_groups/15394/RP",
                     "prayedCount": 12,
                     "summary": "\(nationSummary)",
                     "religion": "Islam", "language": "Tausug", "bibleStatus": "Stand-in until the server sends it",
                     "prayerPoints": [
                       "Pray for Tausug believers to stand firm and share Jesus with their families.",
                       "Pray for peace and safety across the Sulu islands.",
                       "Pray for the Bible and Christian radio in Tausug to reach many homes."
                     ]},
          "requests": [
            {"id": "pray-gatbo-families", "tag": "Community Bible studies", "prayedCount": 31,
             "body": "The families we visit this week.", "postedAt": "\(posted(0.1))"},
            {"id": "pray-joy-mother", "prayedCount": 19,
             "body": "Joy's mother has surgery on Monday. Pray it goes well, and that she isn't afraid going in.",
             "postedAt": "\(posted(2))"},
            {"id": "pray-school-fund", "tag": "School fund", "prayedCount": 7,
             "body": "Eight more kids to pay for this school year.", "postedAt": "\(posted(9))"}
          ]
        }
        """
    }
}

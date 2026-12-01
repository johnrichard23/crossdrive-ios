/// Where the Pray stack can go.
enum PrayRoute: Hashable {
    /// One prayer request on its own page.
    case request(HomePrayer.ID)
    /// The people group of the day, with Joshua Project's profile.
    case nation
}

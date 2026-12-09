/// When each part of a page starts, in seconds after the page arrives (canvas S01, S01b, S01c).
/// shortcut: kept here with the screen, not in DesignSystem.Motion, until another screen
/// needs the same stagger.
enum OnboardingTiming {
    /// The first page's text waits for its photo to fade in.
    static let textAfterPhoto = 0.35
    /// Later pages start as they slide in.
    static let textAfterSlide = 0.15
    /// The message follows the title.
    static let messageAfterTitle = 0.1
    /// The truck drives in just after the mark behind it.
    static let truckAfterMark = 0.1
}

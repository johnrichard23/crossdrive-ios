import SwiftUI

/// One page of onboarding: a picture, a title and a line of text.
struct OnboardingPage: Identifiable, Sendable {
    enum Hero: Sendable {
        /// A photo bleeding off the top. `focus` is the part of the picture to keep in view
        /// when it is cropped to fit (0 is the left or top edge, 1 the right or bottom).
        case photo(asset: String, label: LocalizedStringResource, focus: UnitPoint)
        /// The purple mark with the CrossDrive pickup driving in.
        case truck
    }

    struct Title: Sendable {
        let top: LocalizedStringResource
        let bottom: LocalizedStringResource
        let loudIsTop: Bool
    }

    let id: String
    let hero: Hero
    /// The title is two short lines; `loudIsTop` picks the one in bold white, the other is muted
    /// (§17).
    let title: Title
    let message: LocalizedStringResource
}

extension OnboardingPage {
    static let truckAsset = "Onboarding/Truck"
    static let markAsset = "Logo/Mark"

    /// The three pages, word for word from canvas boards S01, S01b and S01c.
    static let canvas = [
        OnboardingPage(
            id: "gospel",
            hero: .photo(
                asset: "Onboarding/Teaching",
                label: "A young woman teaching two children from a booklet in a garden",
                focus: UnitPoint(x: 0.22, y: 0.5)
            ),
            title: Title(top: "Bringing", bottom: "the gospel", loudIsTop: false),
            message: """
            Bringing the powerful message of the Gospel, about a holy God who saves sinners by \
            grace through faith on the person and finished work of Jesus Christ.
            """
        ),
        OnboardingPage(
            id: "need",
            hero: .photo(
                asset: "Onboarding/Umbrella",
                label: """
                Two children sharing an umbrella, walking arm in arm past rice fields in the rain
                """,
                focus: UnitPoint(x: 0.4, y: 0.3)
            ),
            title: Title(top: "Where the need", bottom: "is deepest", loudIsTop: false),
            message: """
            To the less reached, to the most vulnerable and to the places where Christ has not \
            been named yet.
            """
        ),
        OnboardingPage(
            id: "trips",
            hero: .truck,
            title: Title(top: "One trip", bottom: "at a time.", loudIsTop: true),
            message: """
            Through mission trips, mission camps, mission conferences, bible studies, school fund \
            for kids, mission and skill-building workshops
            """
        ),
    ]
}

import Foundation

/// A switch for one feature. Define each as a `static let` in an extension of
/// this type, with the value it has when nothing says otherwise. The debug menu
/// has no flag toggles right now: add them back with the first flag.
struct FeatureFlag: Hashable, Sendable {
    let key: String
    let defaultValue: Bool
}

protocol FeatureFlags: Sendable {
    func isEnabled(_ flag: FeatureFlag) -> Bool
}

/// Flags from the code's defaults. In Debug and Staging builds `setOverride`
/// can change one (stored in `UserDefaults`); a Release build never reads
/// an override.
///
/// A remote-config vendor replaces this with its own `FeatureFlags`.
struct LocalFeatureFlags: FeatureFlags {
    private let defaults: UserDefaults?

    /// `nil` ignores overrides entirely (previews).
    init(defaults: UserDefaults? = .standard) {
        self.defaults = defaults
    }

    func isEnabled(_ flag: FeatureFlag) -> Bool {
        #if DEBUG || STAGING
            if let override = defaults?.object(forKey: Self.overrideKey(flag)) as? Bool {
                return override
            }
        #endif
        return flag.defaultValue
    }

    #if DEBUG || STAGING
        func setOverride(_ value: Bool?, for flag: FeatureFlag) {
            if let value {
                defaults?.set(value, forKey: Self.overrideKey(flag))
            } else {
                defaults?.removeObject(forKey: Self.overrideKey(flag))
            }
        }
    #endif

    private static func overrideKey(_ flag: FeatureFlag) -> String {
        "flag.\(flag.key)"
    }
}

/// UserDefaults is documented as thread-safe.
extension LocalFeatureFlags: @unchecked Sendable {}

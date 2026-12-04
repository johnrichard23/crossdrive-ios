import Foundation
import OSLog
import Sentry

/// Sends crashes and non-fatal errors to Sentry, with nothing personal in them:
/// no messages, breadcrumbs, screenshots or addresses, and the user only as an id.
struct SentryCrashReporter: CrashReporter {
    /// Starts Sentry, or returns `nil` in Debug builds (so tests too) and in a
    /// build that has no `SENTRY_DSN`.
    static func start() -> SentryCrashReporter? {
        #if DEBUG
            return nil
        #else
            let info = Bundle.main.infoDictionary ?? [:]
            guard let dsn = dsn(in: info) else {
                AppLog.app.error("Crash reporting is off: SENTRY_DSN is missing or not https")
                return nil
            }
            SentrySDK.start { options in
                configure(options, dsn: dsn)
                options.environment = info["APP_ENVIRONMENT"] as? String ?? "release"
            }
            return SentryCrashReporter()
        #endif
    }

    func record(_ error: any Error, context: String) {
        SentrySDK.capture(error: Self.reportable(error)) { scope in
            scope.setTag(value: context, key: "context")
        }
    }

    func setUserID(_ id: String?) {
        SentrySDK.setUser(id.map { Sentry.User(userId: $0) })
    }

    static func dsn(in info: [String: Any]) -> String? {
        let value = (info["SentryDSN"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        guard let url = URL(string: value), url.scheme == "https",
              url.host() != nil else { return nil }
        return value
    }

    static func configure(_ options: Options, dsn: String) {
        options.dsn = dsn
        options.sendDefaultPii = false
        options.attachScreenshot = false
        options.attachViewHierarchy = false
        // Off, so Sentry hooks into no screens, requests or files.
        options.enableSwizzling = false
        options.enableAutoBreadcrumbTracking = false
        options.enableNetworkBreadcrumbs = false
        options.maxBreadcrumbs = 0
        options.enableAutoSessionTracking = false
        options.enableCaptureFailedRequests = false
        options.enableAutoPerformanceTracing = false
        // A crash report must not copy strings out of memory.
        options.enableMemoryIntrospection = false
        options.beforeSend = { scrub($0) }
    }

    /// Last stop before an event leaves the phone: drops every free text.
    static func scrub(_ event: Sentry.Event) -> Sentry.Event {
        event.message = nil
        event.error = nil
        event.breadcrumbs = nil
        event.extra = nil
        event.request = nil
        event.serverName = nil
        event.user = event.user?.userId.map { Sentry.User(userId: $0) }
        for exception in event.exceptions ?? [] {
            exception.value = nil
            exception.mechanism?.desc = nil
            exception.mechanism?.data = nil
        }
        return event
    }

    /// The error as its type and status code only: its own text can carry the
    /// server's words.
    static func reportable(_ error: any Error) -> NSError {
        NSError(domain: AppLog.summary(error), code: 0)
    }
}

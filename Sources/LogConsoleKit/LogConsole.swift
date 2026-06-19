import Foundation
import SwiftData

#if os(iOS)
import UIKit
#endif

/// The capture-side API. Used by the HOST app (the app being debugged) —
/// not by the viewer app. The viewer app reads the same data via
/// LogConsoleContainer.shared(containerID:) directly, with SwiftData
/// @Query, rather than going through this class.
@MainActor
public final class LogConsole {
    public static let shared = LogConsole()

    private var context: ModelContext?
    private var currentSession: Session?

    private init() {}

    /// Call once at app launch, as early as possible.
    public func start(containerID: String, appVersion: String) {
        let container = LogConsoleContainer.shared(containerID: containerID)
        let context = ModelContext(container)
        self.context = context

        attachPendingCrashIfAny(context: context)

        let session = Session(
            appName: Self.appDisplayName(),
            appVersion: appVersion,
            deviceName: Self.deviceName(),
            osVersion: Self.osVersionString()
        )
        context.insert(session)
        currentSession = session
        Self.save(context)

        CrashCapture.install()
    }

    // A crash captured last launch belongs to the session that was active
    // then, not the new one we're about to create above — so this runs
    // first, attaches to whichever session was most recently started, and
    // only then does start() create today's fresh session.
    private func attachPendingCrashIfAny(context: ModelContext) {
        guard let pending = CrashCapture.consumePendingCrash() else { return }

        var descriptor = FetchDescriptor<Session>(sortBy: [SortDescriptor(\.startedAt, order: .reverse)])
        descriptor.fetchLimit = 1
        guard let lastSession = try? context.fetch(descriptor).first else { return }

        let crash = CrashRecord(reason: pending.reason, stackTrace: pending.trace, thread: pending.thread)
        lastSession.crash = crash
        lastSession.crashed = true
        context.insert(crash)
        Self.save(context)

        print("LogConsole attached a crash from the previous launch to session started \(lastSession.startedAt)")
    }

    public func log(_ message: String, tag: String, level: LogLevel = .info) {
        guard let context, let session = currentSession else { return }
        let entry = LogEntry(message: message, tag: tag, level: level)
        entry.session = session
        context.insert(entry)
        Self.save(context)
    }

    // Deliberately not `try?` — a silently swallowed save error here looks
    // identical to "nothing went wrong," which is exactly what made the
    // CloudKit setup issues hard to diagnose during initial integration.
    // Printing is good enough for a developer tool; the host app's own
    // logging isn't going to capture failures of the logger itself.
    private static func save(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            print("LogConsole failed to save: \(error)")
        }
    }

    // CFBundleDisplayName is what's actually shown under the app icon on a
    // device — far more recognizable than the raw bundle identifier this
    // used to fall back to immediately. Existing sessions captured before
    // this change keep showing the bundle identifier; this only affects
    // sessions created from here on, there's no retroactive migration.
    private static func appDisplayName() -> String {
        let info = Bundle.main.infoDictionary
        return (info?["CFBundleDisplayName"] as? String)
            ?? (info?["CFBundleName"] as? String)
            ?? Bundle.main.bundleIdentifier
            ?? "unknown"
    }

    private static func deviceName() -> String {
        #if os(iOS)
        UIDevice.current.name
        #else
        Host.current().localizedName ?? "Mac"
        #endif
    }

    private static func osVersionString() -> String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }
}

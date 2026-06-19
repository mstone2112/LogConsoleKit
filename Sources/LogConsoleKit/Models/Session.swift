import Foundation
import SwiftData

// CloudKit mirroring rules, learned the hard way during initial integration:
// every stored property needs a default value, and every relationship needs
// BOTH sides declared — a relationship with only one side (no matching
// property + inverse: on the other model) builds and passes in-memory tests
// fine, but crashes at runtime once CloudKit is actually involved, with an
// error like "CloudKit integration requires that all relationships have an
// inverse." There's no compile-time check for this.
@Model
public final class Session {
    public var startedAt: Date = Date.now
    public var appName: String = ""
    public var appVersion: String = ""
    public var deviceName: String = ""
    public var osVersion: String = ""
    public var crashed: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \LogEntry.session)
    public var entries: [LogEntry]? = []

    @Relationship(deleteRule: .cascade, inverse: \CrashRecord.session)
    public var crash: CrashRecord?

    public init(appName: String, appVersion: String, deviceName: String, osVersion: String) {
        self.startedAt = .now
        self.appName = appName
        self.appVersion = appVersion
        self.deviceName = deviceName
        self.osVersion = osVersion
    }
}

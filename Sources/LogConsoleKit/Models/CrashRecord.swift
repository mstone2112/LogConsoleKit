import Foundation
import SwiftData

@Model
public final class CrashRecord {
    public var reason: String = ""
    public var stackTrace: String = ""
    public var thread: String = ""
    public var capturedAt: Date = Date.now
    public var session: Session?

    public init(reason: String, stackTrace: String, thread: String) {
        self.reason = reason
        self.stackTrace = stackTrace
        self.thread = thread
        self.capturedAt = .now
    }
}

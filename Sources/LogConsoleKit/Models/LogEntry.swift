import Foundation
import SwiftData

public enum LogLevel: Int, Codable, CaseIterable, Sendable {
    case debug = 0
    case info = 1
    case notice = 2
    case warning = 3
    case error = 4
    case fault = 5

    public var label: String {
        switch self {
        case .debug: "Debug"
        case .info: "Info"
        case .notice: "Notice"
        case .warning: "Warning"
        case .error: "Error"
        case .fault: "Fault"
        }
    }
}

// All stored properties have default values, and the one relationship is
// optional. This is required for SwiftData's CloudKit mirroring — a model
// with a required (non-optional, no-default) property or a unique
// constraint will fail to sync silently at runtime, not at compile time,
// so it's worth keeping this invariant intact in any future edits.
@Model
public final class LogEntry {
    public var timestamp: Date = Date.now
    public var message: String = ""
    public var tag: String = ""
    public var levelRaw: Int = LogLevel.info.rawValue
    public var session: Session?

    public var level: LogLevel {
        get { LogLevel(rawValue: levelRaw) ?? .info }
        set { levelRaw = newValue.rawValue }
    }

    public init(timestamp: Date = .now, message: String, tag: String, level: LogLevel) {
        self.timestamp = timestamp
        self.message = message
        self.tag = tag
        self.levelRaw = level.rawValue
    }
}

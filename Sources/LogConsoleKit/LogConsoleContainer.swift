import Foundation
import SwiftData

public enum LogConsoleContainer {
    /// Builds the shared, CloudKit-backed model container.
    ///
    /// Call this with the SAME containerID from both sides of the system:
    /// the host app embedding LogConsoleKit (writing logs) and the viewer
    /// app (reading them). They must also both have the matching iCloud
    /// container added under Signing & Capabilities in Xcode, or this will
    /// build successfully but never actually sync anything.
    ///
    /// containerID format: "iCloud.com.yourcompany.yourappname"
    public static func shared(containerID: String) -> ModelContainer {
        let schema = Schema([LogEntry.self, Session.self, CrashRecord.self])
        let configuration = ModelConfiguration(
            schema: schema,
            cloudKitDatabase: .private(containerID)
        )
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to create LogConsole model container: \(error)")
        }
    }
}

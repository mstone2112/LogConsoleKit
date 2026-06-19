import Testing
import SwiftData
@testable import LogConsoleKit

@Suite("LogConsoleKit core")
struct LogConsoleKitTests {

    private func makeInMemoryContext() throws -> ModelContext {
        let schema = Schema([LogEntry.self, Session.self, CrashRecord.self])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        return ModelContext(container)
    }

    @Test("Logging an entry persists it under the current session")
    func loggingPersistsEntry() throws {
        let context = try makeInMemoryContext()

        let session = Session(appName: "TestApp", appVersion: "1.0", deviceName: "Simulator", osVersion: "17.0")
        context.insert(session)

        let entry = LogEntry(message: "hello", tag: "network", level: .info)
        entry.session = session
        context.insert(entry)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<LogEntry>())
        #expect(fetched.count == 1)
        #expect(fetched.first?.message == "hello")
        #expect(fetched.first?.session?.appName == "TestApp")
    }

    @Test("Filtering by tag returns only matching entries")
    func filterByTag() throws {
        let context = try makeInMemoryContext()

        context.insert(LogEntry(message: "a", tag: "network", level: .info))
        context.insert(LogEntry(message: "b", tag: "auth", level: .error))
        try context.save()

        let predicate = #Predicate<LogEntry> { $0.tag == "network" }
        let fetched = try context.fetch(FetchDescriptor<LogEntry>(predicate: predicate))
        #expect(fetched.count == 1)
        #expect(fetched.first?.message == "a")
    }

    @Test("A session marked crashed carries its crash record")
    func sessionCrashLink() throws {
        let context = try makeInMemoryContext()

        let session = Session(appName: "TestApp", appVersion: "1.0", deviceName: "Simulator", osVersion: "17.0")
        let crash = CrashRecord(reason: "EXC_BAD_ACCESS", stackTrace: "0 frame\n1 frame", thread: "Thread 1")
        session.crash = crash
        session.crashed = true
        context.insert(session)
        context.insert(crash)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<Session>())
        #expect(fetched.first?.crashed == true)
        #expect(fetched.first?.crash?.reason == "EXC_BAD_ACCESS")
    }

    @Test("Crash file format round-trips through write and consume")
    func crashFileRoundTrip() throws {
        CrashCapture.writeCrashFile(reason: "Signal 11: Segmentation fault", thread: "main", trace: "0 frame\n1 frame\n2 frame")

        let consumed = CrashCapture.consumePendingCrash()
        #expect(consumed?.reason == "Signal 11: Segmentation fault")
        #expect(consumed?.thread == "main")
        #expect(consumed?.trace == "0 frame\n1 frame\n2 frame")

        // Consuming should also delete the file — a second read finds nothing.
        #expect(CrashCapture.consumePendingCrash() == nil)
    }
}

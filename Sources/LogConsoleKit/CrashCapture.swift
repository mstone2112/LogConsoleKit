import Foundation

#if canImport(Darwin)
import Darwin
#endif

// Captures fatal signals and uncaught exceptions.
//
// Persisting via SwiftData has to wait until the NEXT app launch — the
// process is terminating, and SwiftData's own machinery (memory
// allocation, locks, CloudKit calls) is not safe to invoke from inside a
// signal handler. Calling it here is more likely to hang the crash itself
// than to successfully save anything. So this only writes a small flat
// file using raw POSIX file calls, and LogConsole.start() picks it up
// and turns it into a real CrashRecord on the next launch.
//
// This is a deliberately simple, best-effort capture — not a full
// replacement for a dedicated crash reporting library. String formatting
// before the write still allocates memory, which isn't strictly
// async-signal-safe either; that's a known, accepted simplification for
// this phase, not an oversight. If crash-capture reliability becomes
// important later, that's the seam to revisit.

// A top-level function, not a static method — Swift reliably forms a C
// function pointer (what signal() requires) from a plain global function,
// but the same isn't guaranteed for a method inside a type, even a static
// one with no captures. This was the actual cause of a real build failure,
// not theoretical caution.
private func logConsoleSignalHandler(_ signalValue: Int32) {
    let reason = "Signal \(signalValue): \(String(cString: strsignal(signalValue)))"
    let trace = Thread.callStackSymbols.joined(separator: "\n")
    CrashCapture.writeCrashFile(reason: reason, thread: Thread.isMainThread ? "main" : "background", trace: trace)

    // Restore default handling and re-raise, so the OS still produces its
    // own crash log and terminates the process normally — we're only
    // piggybacking on the signal, not replacing how it's handled.
    signal(signalValue, SIG_DFL)
    raise(signalValue)
}

// Same reasoning as logConsoleSignalHandler above — a closure defined
// inline inside a method is still treated as capturing context by the
// compiler, even with nothing obviously captured, and NSSetUncaughtExceptionHandler
// requires a real C function pointer just like signal() does.
private func logConsoleUncaughtExceptionHandler(_ exception: NSException) {
    let reason = exception.reason ?? "Uncaught exception: \(exception.name.rawValue)"
    let trace = exception.callStackSymbols.joined(separator: "\n")
    CrashCapture.writeCrashFile(reason: reason, thread: "main", trace: trace)
}

enum CrashCapture {
    private static let crashFilePath: String = {
        let dir = NSSearchPathForDirectoriesInDomains(.cachesDirectory, .userDomainMask, true).first ?? NSTemporaryDirectory()
        return dir + "/logconsole_pending_crash.txt"
    }()

    private static let threadMarker = "\n<<LOGCONSOLE_THREAD>>\n"
    private static let traceMarker = "\n<<LOGCONSOLE_TRACE>>\n"

    /// Call once at launch, after start() has set up the session, so a
    /// crash always has a session to attach to.
    static func install() {
        for sig in [SIGABRT, SIGILL, SIGSEGV, SIGFPE, SIGBUS, SIGTRAP] {
            signal(sig, logConsoleSignalHandler)
        }

        NSSetUncaughtExceptionHandler(logConsoleUncaughtExceptionHandler)
    }

    // Internal rather than private so tests can exercise the write/read
    // round trip directly — actually raising a signal in a test would take
    // the test runner down with it, so this is the only way to test the
    // file format itself.
    static func writeCrashFile(reason: String, thread: String, trace: String) {
        let content = reason + threadMarker + thread + traceMarker + trace
        guard let data = content.data(using: .utf8) else { return }
        let fd = open(crashFilePath, O_WRONLY | O_CREAT | O_TRUNC, 0o644)
        guard fd >= 0 else { return }
        data.withUnsafeBytes { _ = write(fd, $0.baseAddress, $0.count) }
        close(fd)
    }

    /// Returns the pending crash from the previous launch, if any, and
    /// deletes the file. Safe to call from normal app code — this is not
    /// called from inside a signal handler.
    static func consumePendingCrash() -> (reason: String, thread: String, trace: String)? {
        guard let content = try? String(contentsOfFile: crashFilePath, encoding: .utf8) else { return nil }
        try? FileManager.default.removeItem(atPath: crashFilePath)

        let reasonAndRest = content.components(separatedBy: threadMarker)
        guard reasonAndRest.count == 2 else { return nil }
        let threadAndTrace = reasonAndRest[1].components(separatedBy: traceMarker)
        guard threadAndTrace.count == 2 else { return nil }

        return (reason: reasonAndRest[0], thread: threadAndTrace[0], trace: threadAndTrace[1])
    }
}

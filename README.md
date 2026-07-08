[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fmstone2112%2FLogConsoleKit%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/mstone2112/LogConsoleKit)
[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fmstone2112%2FLogConsoleKit%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/mstone2112/LogConsoleKit)

LogConsoleKit is a Swift Package that captures your app's logs and crashes during development and testing, syncing them privately through your own iCloud account to the LogConsole companion viewer app on iPhone, iPad, and Mac.
# LogConsoleKit

The capture SDK and crash-capture mechanism, with CloudKit sync. This gets
you to: your app's logs and crashes flowing into your own private CloudKit
database, verifiable right now via Apple's own developer dashboard (step 6
below). It does **not** yet include a viewer app UI to browse those logs
from your own interface — that's a separate, not-yet-built phase. If you
finish this guide and don't see a log-browsing screen anywhere, that's
expected, not a sign you missed a step.

Follow this document in order. Every step below exists because skipping it
caused a specific, confirmed failure during initial integration — they're
listed here so you don't have to rediscover them.

## What's in this package

- `LogEntry`, `Session`, `CrashRecord` — SwiftData models, written so they're
  valid for CloudKit mirroring (every stored property has a default, every
  relationship is declared on both sides with a matching inverse). This
  constraint is load-bearing: a relationship declared on only one side
  builds and passes in-memory tests fine, but crashes at runtime the moment
  CloudKit is involved. If you add a new relationship later, declare both
  sides together, in the same edit.
- `LogConsoleContainer` — builds the shared `ModelContainer` pointed at a
  CloudKit private database. Both the host app and the viewer app call this
  with the same container ID.
- `LogConsole` — the capture API. Only the HOST app (the app being debugged)
  calls this. The viewer app talks to the models directly via SwiftData
  `@Query`, not through this class. Save failures print to the console
  rather than failing silently — if logging itself breaks, you want to see
  that immediately rather than just getting no data with no explanation.

## Prerequisites — check these before opening Xcode

1. **A paid Apple Developer Program membership** ($99/year), not just a free
   Apple ID. CloudKit specifically requires this to provision; without it,
   adding the iCloud capability fails at the signing step.
2. **No pending agreement blocking your account.** Sign in at
   `https://appstoreconnect.apple.com` and check for a banner asking you to
   accept an updated Program License Agreement. If one exists and you skip
   it, Xcode will fail to refresh your provisioning profile and report
   confusing, unrelated-looking capability errors (missing Push
   Notifications, missing iCloud, missing container) that have nothing to
   do with your actual project settings.
3. **Your test device(s) are signed into iCloud.** Settings → top of the
   screen should show your name, not "Sign in to your iPhone/iPad."

## Required end state — two folders, side by side

```
~/Developer/LogConsole/
  LogConsoleKit/          ← this package. Package.swift sits directly inside.
  LogConsoleApp/          ← the Xcode project you create in step 2 below.
```

The single most common mistake here is creating the new Xcode project and
saving it *inside* the `LogConsoleKit` folder, so it becomes a child of the
package instead of a sibling next to it:

```
NOT THIS:
~/Developer/LogConsole/
  LogConsoleKit/
    LogConsoleApp/        ← wrong — nested inside the package
    Package.swift
```

If you do this, Xcode's "Add Local Package" file picker will often default
into that nested app folder, and since it has no `Package.swift` in it,
you'll get "Cannot select this directory... contains a valid Package.swift
file" — the package is fine, you're just pointed at the wrong folder.

A second, sneakier version of the same mistake: an Xcode project folder
contains two things named identically by default — the project root, and
the inner source subfolder inside it (both get the product's name). If
you're moving a misplaced project folder by hand, dragging the wrong one of
those two out can separate the project root from its own source files,
breaking it. If that happens, it's faster to delete the whole thing and
recreate it (step 2) than to reassemble it — there's nothing in a freshly
created project worth saving.

## Step 1 — place this package

Unzip or move this folder to `~/Developer/LogConsole/LogConsoleKit/`.
Confirm in Finder: opening that folder should show `Package.swift` directly
inside it, not inside another folder.

## Step 2 — create the app project

In Xcode: **File → New → Project…**. In the platform-category list on the
left of that dialog, select **Multiplatform** — not "iOS" and not "macOS"
individually; those tabs only offer single-platform templates, which is why
you'd otherwise be stuck picking one or the other. Under Multiplatform,
choose **App**.

If your Xcode version doesn't show a Multiplatform option at all: create it
as a plain iOS app instead (still named `LogConsoleApp`, same Product Name
rules below), then add Mac afterward — select the project → select the
target → **General** tab → find **Supported Destinations** → click **+** →
add **Mac**. Either path ends up in the same place.

Product Name: `LogConsoleApp`. Don't use spaces, and don't use anything
close to "LogConsoleKit" — a name that's almost-but-not-quite the same as
the package is exactly what caused folders to get dragged into the wrong
place during initial integration, because file pickers showed two
near-identical names.

**Uncheck "Use Core Data"** if the dialog offers it. The template's Core
Data boilerplate (`Persistence.swift`, a `.xcdatamodeld` file, and
`@FetchRequest`/`NavigationView` code in `ContentView.swift`) is unrelated
to this package, which uses SwiftData instead, and it generates console
noise ("Context in environment is not connected to a persistent store
coordinator") once the app actually runs. Skipping it now avoids deleting
it later.

When Xcode asks where to save, navigate to `~/Developer/LogConsole/` itself
(the parent folder) — not into the `LogConsoleKit` folder — then save.

Verify in Finder before going further: `~/Developer/LogConsole/` should show
exactly two folders, `LogConsoleKit` and `LogConsoleApp`, neither nested
inside the other.

## Step 3 — add the package dependency

Select the project file in the navigator → select the `LogConsoleApp`
target → the **General** tab → scroll to **Frameworks, Libraries, and
Embedded Content** → click **+** → **Add Other…** → **Add Package
Dependency…** → click **Add Local…** → navigate to the `LogConsoleKit`
folder. Before clicking Open, check the dialog's file list: you should see
`Package.swift` listed directly — if you instead see a `.xcodeproj` file or
`ContentView.swift`, you're one level too deep inside the wrong folder.

A dialog titled **"Choose Package Products for LogConsoleKit"** will
appear, showing `LogConsoleKit` with "Add to Target" set to **None** — this
is not yet finished. Click that dropdown and select your `LogConsoleApp`
target (if you ended up with two separate iOS/macOS targets rather than one
shared one, select it for both), then click **Add Package**.

## Step 4 — enable CloudKit

Same target → **Signing & Capabilities** tab. (If you ended up with two
separate iOS/macOS targets rather than one shared one, repeat everything
below for both — entitlements are per-target, so a capability added to only
one won't apply to the other.)

- Check the **Team** dropdown first — needs your paid developer account
  selected. If it's not listed, add it under **Xcode → Settings →
  Accounts**.
- Click **+ Capability** → add **iCloud** → check **CloudKit** under it →
  under **Containers**, click **+** and create a container, e.g.
  `iCloud.com.yourname.logconsole`.
- Click **+ Capability** again → add **Background Modes** → check **Remote
  notifications**. CloudKit's sync relies on silent push to know when to
  fetch changes; without this, you'll see a runtime warning about the
  `remote-notification` background mode being required, and sync between
  devices won't actually work even though nothing crashes.

**Write down the exact container ID string you just created.** The next
step requires using that exact string, character for character — a
placeholder or mistyped container ID is the single most common cause of a
"BadContainer" / "Couldn't get container configuration from the server"
error, and it won't show up until runtime, not at build time.

## Step 5 — smoke test

In `LogConsoleAppApp.swift` (the app's entry point), add the import and an
`init()`:

```swift
import SwiftUI
import LogConsoleKit

@main
struct LogConsoleAppApp: App {
    init() {
        LogConsole.shared.start(containerID: "iCloud.com.yourname.logconsole", appVersion: "1.0")
        LogConsole.shared.log("test entry", tag: "smoke-test", level: .info)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

Replace `"iCloud.com.yourname.logconsole"` with the **exact** string you
wrote down in step 4 — not the placeholder shown above. Copy-paste it
rather than retyping it.

To run it: near the top-left of the Xcode window, next to the Run (▶) and
Stop buttons, there's a destination selector. Click it and choose a
**Simulator** (e.g. "iPhone 16 Pro") — see the note below on why Simulator
first. Then press the Run button, or `Cmd+R`.

**Run on a Simulator first**, not a physical device. Physical-device runs
can fail for reasons that have nothing to do with this package — a common
one is Xcode reporting "The developer disk image could not be mounted on
this device," which is a known Xcode/device-pairing issue (try: confirm
Developer Mode is on under the device's Settings → Privacy & Security;
confirm both machines have a working internet connection; unplug and
replug; restart both devices). Confirming everything works on a Simulator
first means that if a physical device then has trouble, you know it's a
device-connection issue, not a code or CloudKit problem.

This step won't display anything on screen — there's no UI yet, just the
default template's empty view. Success means the app launches without
crashing. If something's wrong with the CloudKit setup specifically, you'll
see a line in the console starting with `LogConsole failed to save`, or in
more serious cases the app will terminate with a message starting `Fatal
error: Failed to create LogConsole model container`. Either message tells
you exactly what broke.

## Step 6 — verify it actually synced

Go to `https://icloud.developer.apple.com/dashboard/`, sign in with the
same Apple ID.

1. At the top of the page, click the container name shown — it's a dropdown,
   and it may default to a *different* container from a previous project.
   Select the one matching the exact string from step 4.
2. Switch the database dropdown from **Public Database** to **Private
   Database**.
3. Click **Record Type**. Right after a successful run, you should see
   `CD_Session` and `CD_LogEntry` alongside the default `Users` entry — the
   `CD_` prefix is how SwiftData's CloudKit mirroring names its record
   types. If you only ever see `Users` and nothing else no matter how long
   you wait, the schema never reached CloudKit — that points back to step 4
   or step 5, not to something being merely slow.
4. Select `CD_Session`, then click **Query Records**.

If this returns "Field 'recordName' is not marked queryable" — that's a
dashboard quirk, not a sync failure: querying with no filter defaults to
querying by internal record ID, which isn't queryable by default. Click
**Add filter or sort to query**, add a **sort** on the system field
**Modified** (descending), and query again.

A row appearing with your app's name and device info is full end-to-end
confirmation: capture, local save, and CloudKit export all working.

## Phase 2 — crash capture

`LogConsole.shared.start()` now also arms crash capture automatically — no
separate call needed. A fatal signal or uncaught exception writes a small
file using only low-level system calls (SwiftData and CloudKit aren't safe
to call from inside a signal handler, since the process is already
terminating), and the *next* call to `start()` checks for that file,
attaches it as a `CrashRecord` on whichever session was active when it
happened, and deletes the file.

**To verify this actually works**, you have to cause a real crash — there's
no way to test a signal handler safely from inside a unit test, since
raising a real signal would take the test runner down with it (that's why
the included tests only cover the file format itself, not an actual
signal). Steps:

1. Run the app once normally (so a session exists).
2. Temporarily add a deliberate crash somewhere reachable, e.g. a button
   action or right after the smoke-test lines in `LogConsoleAppApp.swift`:
   `fatalError("manual crash test")`.
3. Run again. It should crash immediately, as expected.
4. Remove the deliberate crash line, then run a third time. Check the
   Xcode console for a line starting with `LogConsole attached a crash
   from the previous launch` — that confirms the file was written, read
   back, and attached correctly.
5. To see it in CloudKit: same Dashboard steps as phase 1, but select
   `CD_CrashRecord` as the Record Type instead of `CD_Session`.

## Troubleshooting — noise vs. real problems

These appear in the Xcode console and are **expected, not bugs**:

- `Error updating background task request: ...BGSystemTaskSchedulerErrorDomain
  Code=3` and `updateTaskRequest called for an already running/updated
  task` — a known, Apple-acknowledged scheduling-contention message when a
  new CloudKit export task is scheduled while one is already running. It
  retries automatically; nothing to fix.
- `Failed to send CA Event for app launch measurements` — unrelated Apple
  analytics telemetry, not connected to this package.
- `Context in environment is not connected to a persistent store
  coordinator` — only appears if Core Data template boilerplate was kept
  instead of skipped in step 2 (or not yet deleted). Delete
  `Persistence.swift` and the `.xcdatamodeld` file, and remove the
  `@FetchRequest`/Core Data code from `ContentView.swift`, to clear it.

These are real and need the listed fix:

| Message contains | Cause | Fix |
|---|---|---|
| `Couldn't get container configuration from the server for container "..."` / `BadContainer` | Container ID in code doesn't match a real container (often a leftover placeholder) | Use the exact string from step 4, copy-pasted, in step 5's code |
| `relationships have an inverse` | A SwiftData relationship declared on only one model | Already fixed in this package's shipped models; if you add new relationships, declare both sides together |
| `doesn't include the iCloud capability` / `doesn't include the Push Notifications capability` | Stale provisioning profile, often from a pending agreement | Accept any pending agreement at appstoreconnect.apple.com, then refresh profiles: Xcode → Settings → Accounts → your team → refresh icon |
| `Cannot select this directory... valid Package.swift file` | Pointed at the wrong folder in Add Local Package | Confirm the folder shown in the dialog contains `Package.swift` directly, per step 3 |
| `A C function pointer can only be formed from a reference to a 'func' or a literal closure` / `A C function pointer cannot be formed from a closure that captures context` | A signal or exception handler was written as a method or inline closure inside a type, rather than a top-level function | Already fixed in this package — both of `CrashCapture`'s handlers are top-level `private func` declarations, not methods or nested closures, since Swift doesn't reliably treat the latter as capture-free |

## License

MIT — see `LICENSE`. Use this in your own apps, fork it, modify it, ship it.

## Running the included tests

These run against an in-memory store, no CloudKit or network involved, so
they work in any environment with Xcode installed: **Product → Test** (⌘U)
in Xcode after adding this package to a project, or `swift test` from the
`LogConsoleKit` folder in Terminal if you have the Swift toolchain installed
standalone. Note that these tests cannot catch CloudKit-specific schema
issues like the missing-inverse-relationship bug described above — that
class of bug only surfaces once CloudKit mirroring is actually involved, not
against an in-memory store. Treat passing tests as confirmation of the
capture logic, not of CloudKit compatibility.

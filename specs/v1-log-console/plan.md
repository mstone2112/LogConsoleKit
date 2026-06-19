# Log console — v1 plan

## Positioning
Solo and small-team iOS developers debugging their own apps' TestFlight
builds without tethering to Xcode. Not a third-party QA/team workflow tool
(that's a subscription-shaped product; explicitly out of scope for v1).

## Monetization
One-time purchase for the viewer app. SDK is free and open source (MIT),
distributed via Swift Package Manager — this is also the distribution/
discovery channel, not just a licensing choice.

## Platforms
iPhone + Mac for the viewer app, from v1.

## Architecture
One shared Swift package, LogConsoleKit, containing SwiftData models
mirrored to a CloudKit private database. The host app embeds the package
and calls the capture API. The viewer app embeds the same package and
reads the same models via SwiftData queries. CloudKit's private-database
sync does the cross-device work; no custom sync code, no server of our own.

Known constraint carried forward from research: iOS sandboxing means no
app can read another app's or the system's logs — this is why the
SDK-in-host-app model is the only viable architecture, not a design choice.

Known competitor: Pulse (kean), free SDK + paid companion app, mature and
well-reviewed. Differentiation is automatic CloudKit sync (no manual
export/share step, no same-Wi-Fi requirement) and data never leaving the
developer's own iCloud account (vs. vendor-hosted crash/log backends).

## Crash symbolication
Punted for v1: capture raw stack trace + reason, no on-device
symbolication. Documented as a known limitation, not a bug, until a later
phase.

## Phase 1 — lessons from real integration

Two real bugs were found only once actually wired into a CloudKit-backed
project (not caught by in-memory unit tests): a SwiftData relationship
missing its inverse declaration (CloudKit requires both sides), and a
swallowed save error (`try?`) that hid failures instead of surfacing them.
Both are fixed in the shipped package. The README now documents the full
integration path explicitly, including folder/naming discipline, capability
setup order, and a troubleshooting table separating benign console noise
from real errors — written after going through every failure mode once.

## Phase 3 — notes

Core flow (sessions list → tap → crash banner / tag filter / log list)
verified working with real, cross-device-synced data on both iPad and Mac,
using one shared NavigationSplitView-based codebase. Two cosmetic gaps
found, not yet fixed: app rows show the raw bundle identifier rather than a
friendly display name, and long identifiers wrap awkwardly in the list row.
Deliberately deferred, not done: export/share action, and the original
Mac mockup's fuller three-pane (sidebar + table + separate inspector)
layout — the current two-column view serves the same data, just merged
into one detail pane rather than split further.

## Phases
1. SDK package: models, capture API, CloudKit-ready container, unit tests. (done)
2. Crash capture: signal/exception handlers wired to the existing
   recordCrash storage path. (done)
3. Viewer UI: SwiftUI views for iOS and Mac matching the agreed mockups
   (sessions list, tag-filtered log stream, crash trace inspector, export). (done — core flow verified;
   export and the fuller 3-pane Mac layout deferred, see below)
4. App Store packaging: privacy nutrition label, screenshots, TestFlight,
   submission.

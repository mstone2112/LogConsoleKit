import SwiftUI
import SwiftData
import LogConsoleKit

struct ContentView: View {
    @Query(sort: \Session.startedAt, order: .reverse) private var sessions: [Session]
    @State private var selectedSessionID: PersistentIdentifier?

    private var selectedSession: Session? {
        guard let selectedSessionID else { return nil }
        return sessions.first { $0.persistentModelID == selectedSessionID }
    }

    var body: some View {
        NavigationSplitView {
            List(sessions, selection: $selectedSessionID) { session in
                SessionRow(session: session)
                    .tag(session.persistentModelID)
            }
            .navigationTitle("Sessions")
            .overlay {
                if sessions.isEmpty {
                    ContentUnavailableView(
                        "No sessions yet",
                        systemImage: "tray",
                        description: Text("Run an app with LogConsoleKit integrated, signed into the same iCloud account, to see sessions here.")
                    )
                }
            }
        } detail: {
            if let selectedSession {
                SessionDetailView(session: selectedSession)
            } else {
                ContentUnavailableView("Select a session", systemImage: "list.bullet.rectangle")
            }
        }
    }
}

private struct SessionRow: View {
    let session: Session

    private var initials: String {
        let cleaned = session.appName.components(separatedBy: ".").last ?? session.appName
        return String(cleaned.prefix(2)).uppercased()
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(session.crashed ? Color.red.opacity(0.15) : Color.blue.opacity(0.15))
                    .frame(width: 36, height: 36)
                Text(initials)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundStyle(session.crashed ? .red : .blue)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(session.appName)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Text("\(session.deviceName) · \(session.startedAt.formatted(.relative(presentation: .numeric)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if session.crashed {
                Text("Crash")
                    .font(.caption2)
                    .fontWeight(.medium)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Color.red.opacity(0.15))
                    .foregroundStyle(.red)
                    .clipShape(Capsule())
            } else {
                Text("\(session.entries?.count ?? 0)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

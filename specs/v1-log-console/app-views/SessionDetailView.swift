import SwiftUI
import SwiftData
import LogConsoleKit

struct SessionDetailView: View {
    let session: Session

    @State private var selectedTag: String?

    private var allTags: [String] {
        Set((session.entries ?? []).map(\.tag)).sorted()
    }

    private var filteredEntries: [LogEntry] {
        let entries = (session.entries ?? []).sorted { $0.timestamp < $1.timestamp }
        guard let selectedTag else { return entries }
        return entries.filter { $0.tag == selectedTag }
    }

    private var exportText: String {
        var lines: [String] = []
        lines.append("\(session.appName) — \(session.deviceName)")
        lines.append("Started: \(session.startedAt.formatted())")

        if session.crashed, let crash = session.crash {
            lines.append("")
            lines.append("CRASH: \(crash.reason)")
            lines.append("Thread: \(crash.thread)")
            lines.append(crash.stackTrace)
        }

        lines.append("")
        let sortedEntries = (session.entries ?? []).sorted { $0.timestamp < $1.timestamp }
        for entry in sortedEntries {
            lines.append("\(entry.timestamp.formatted()) [\(entry.level.label)] \(entry.tag): \(entry.message)")
        }

        return lines.joined(separator: "\n")
    }

    var body: some View {
        VStack(spacing: 0) {
            if session.crashed, let crash = session.crash {
                CrashBanner(crash: crash)
            }

            if !allTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        TagChip(title: "All", isSelected: selectedTag == nil) {
                            selectedTag = nil
                        }
                        ForEach(allTags, id: \.self) { tag in
                            TagChip(title: tag, isSelected: selectedTag == tag) {
                                selectedTag = tag
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }
            }

            if filteredEntries.isEmpty {
                ContentUnavailableView(
                    "No log entries",
                    systemImage: "doc.text",
                    description: Text(allTags.isEmpty ? "This session has no captured logs." : "No entries match the selected tag.")
                )
            } else {
                List(filteredEntries) { entry in
                    LogEntryRow(entry: entry)
                }
                .listStyle(.plain)
            }
        }
        .navigationTitle(session.appName)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: exportText, subject: Text("\(session.appName) session log"))
            }
        }
    }
}

private struct CrashBanner: View {
    let crash: CrashRecord

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text("Crashed · \(crash.reason)")
                .fontWeight(.medium)
        }
        .font(.subheadline)
        .foregroundStyle(.red)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.red.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal)
        .padding(.top, 8)
    }
}

private struct TagChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.15))
                .foregroundStyle(isSelected ? .white : .secondary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct LogEntryRow: View {
    let entry: LogEntry

    private var levelColor: Color {
        switch entry.level {
        case .debug: .gray
        case .info: .blue
        case .notice: .blue
        case .warning: .orange
        case .error: .red
        case .fault: .red
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(levelColor)
                .frame(width: 6, height: 6)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(entry.timestamp.formatted(date: .omitted, time: .standard)) · \(entry.tag)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Text(entry.message)
                    .font(.callout)
            }
        }
        .padding(.vertical, 2)
    }
}

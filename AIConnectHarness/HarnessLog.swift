import Foundation
import Observation

/// One place where everything the harness sees ends up: messages from the test page, WebKit's delegate
/// callbacks, SFSafariViewController's callbacks and the local server. The Log tab shows it, and each line
/// is also printed, so `xcrun simctl launch --console` captures a run as text.
@MainActor @Observable
final class HarnessLog {
    static let shared = HarnessLog()

    struct Entry: Identifiable {
        let id = UUID()
        let time = Date()
        /// The container or component the line comes from, such as "WKWebView · Facebook".
        let source: String
        let text: String
    }

    private(set) var entries: [Entry] = []

    func add(_ source: String, _ text: String) {
        let entry = Entry(source: source, text: text)
        entries.append(entry)
        print("[harness] [\(source)] \(text)")
        // Also kept in Documents/harness.log, which `xcrun simctl get_app_container booted <id> data` finds.
        if let handle = try? FileHandle(forWritingTo: fileURL) {
            handle.seekToEndOfFile()
            handle.write(Data((line(entry) + "\n").utf8))
            try? handle.close()
        }
    }

    private let fileURL: URL = {
        let url = URL.documentsDirectory.appending(path: "harness.log")
        FileManager.default.createFile(atPath: url.path(), contents: nil)  // A fresh file each launch.
        return url
    }()

    private func line(_ entry: Entry) -> String {
        "\(entry.time.formatted(Date.FormatStyle(date: .omitted, time: .standard))) [\(entry.source)] \(entry.text)"
    }

    func clear() { entries.removeAll() }

    /// The whole log as plain text, for pasting into FINDINGS.md or an issue.
    var text: String {
        entries.map(line).joined(separator: "\n")
    }
}

/// Logs from any thread or actor, such as the server's queue.
func harnessLog(_ source: String, _ text: String) {
    Task { @MainActor in HarnessLog.shared.add(source, text) }
}

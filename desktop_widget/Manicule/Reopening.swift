// Reopening — so quitting loses nothing: the documents that were open come back, unsaved
// text and all, and a file opens where you left off in it, with the tag line you gave it.

import AppKit

enum Reopening {
    /// The Mac's own setting for bringing windows back, here for this app alone. AppKit reads
    /// it, and keeps unsaved text itself instead of asking about it.
    static let key = "NSQuitAlwaysKeepsWindows"
    private static let places = "places"
    private static let most = 200
    private static let plain = "plainOpen"

    /// On, unless Settings turned it off, whatever the Mac does for other apps.
    static func start() {
        let defaults = UserDefaults.standard
        let own = Bundle.main.bundleIdentifier.flatMap { defaults.persistentDomain(forName: $0) }
        if own?[key] == nil { defaults.set(true, forKey: key) }

        // The Mac can't bring your words and scripts back itself, as their names don't say they're text.
        let center = NotificationCenter.default
        center.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let open = NSDocumentController.shared.documents.compactMap(\.fileURL).filter(EditorModel.isPlain)
                UserDefaults.standard.set(open.map(\.path), forKey: plain)
            }
        }
        center.addObserver(forName: NSApplication.didFinishLaunchingNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                let defaults = UserDefaults.standard
                guard defaults.bool(forKey: key) else { return }
                for path in defaults.stringArray(forKey: plain) ?? [] where FileManager.default.fileExists(atPath: path) {
                    try? EditorModel.openPlain(URL(fileURLWithPath: path))
                }
            }
        }
    }

    /// What a tag line starts with; what's after the bar is for your own.
    static let standardTag = "Undo Redo Put Look Words Help | "

    private static var all: [String: [String: Any]] {
        UserDefaults.standard.dictionary(forKey: places) as? [String: [String: Any]] ?? [:]
    }

    /// The selection a file was left with.
    static func place(in file: URL) -> NSRange? {
        guard let kept = all[file.path], let start = kept["start"] as? Int, let length = kept["length"] as? Int else { return nil }
        return NSRange(location: start, length: length)
    }

    static func tag(for file: URL) -> String? { all[file.path]?["tag"] as? String }

    static func keep(_ range: NSRange, tag: String, in file: URL) {
        var all = all
        all[file.path] = ["start": range.location, "length": range.length, "tag": tag, "date": Date()]
        // Only the latest files, so it doesn't grow for ever.
        if all.count > most {
            func date(_ kept: [String: Any]) -> Date { kept["date"] as? Date ?? .distantPast }
            let oldest = all.sorted { date($0.value) < date($1.value) }.prefix(all.count - most)
            for (path, _) in oldest { all[path] = nil }
        }
        UserDefaults.standard.set(all, forKey: places)
    }
}

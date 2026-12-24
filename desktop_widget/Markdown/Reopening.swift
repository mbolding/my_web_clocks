// Reopening — so quitting loses nothing: the documents that were open come back, unsaved
// text and all, and a file opens where you left off in it.

import AppKit

enum Reopening {
    /// The Mac's own setting for bringing windows back, here for this app alone. AppKit reads
    /// it, and keeps unsaved text itself instead of asking about it.
    static let key = "NSQuitAlwaysKeepsWindows"
    private static let places = "places"
    private static let most = 200

    /// On, unless Settings turned it off, whatever the Mac does for other apps.
    static func start() {
        let defaults = UserDefaults.standard
        let own = Bundle.main.bundleIdentifier.flatMap { defaults.persistentDomain(forName: $0) }
        if own?[key] == nil { defaults.set(true, forKey: key) }
    }

    /// The selection a file was left with.
    static func place(in file: URL) -> NSRange? {
        guard let kept = UserDefaults.standard.dictionary(forKey: places)?[file.path] as? [Double], kept.count == 3 else { return nil }
        return NSRange(location: Int(kept[0]), length: Int(kept[1]))
    }

    static func keep(_ range: NSRange, in file: URL) {
        var all = UserDefaults.standard.dictionary(forKey: places) as? [String: [Double]] ?? [:]
        all[file.path] = [Double(range.location), Double(range.length), Date().timeIntervalSince1970]
        // Only the latest files, so it doesn't grow for ever.
        if all.count > most { all = Dictionary(uniqueKeysWithValues: all.sorted { $0.value[2] > $1.value[2] }.prefix(most).map { ($0.key, $0.value) }) }
        UserDefaults.standard.set(all, forKey: places)
    }
}

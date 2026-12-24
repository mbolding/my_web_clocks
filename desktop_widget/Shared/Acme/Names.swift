// Names — file names and the folders they start from.

import Foundation

/// File names as windows show them: whole paths, with the home folder as ~ and a slash
/// after a folder's.
enum Names {
    static let home = NSHomeDirectory()

    static func shown(_ path: String) -> String {
        path == home || path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    static func expanded(_ name: String) -> String {
        name == "~" || name.hasPrefix("~/") ? home + name.dropFirst() : name
    }

    /// The folder a window is in, which its commands run in and its file names start
    /// from, with a slash on the end. It's read from the name alone.
    static func folder(of name: String) -> String {
        let path = expanded(name)
        guard path.hasPrefix("/"), let slash = path.lastIndex(of: "/") else { return home + "/" }
        return String(path[...slash])
    }

    /// The whole path of a name written in a window, tidied of any . and .. parts.
    static func path(_ name: String, in folder: String) -> String {
        let name = expanded(name)
        let whole = name.hasPrefix("/") ? name : folder + name
        var parts: [Substring] = []
        for part in whole.split(separator: "/") where part != "." {
            if part == ".." { _ = parts.popLast() } else { parts.append(part) }
        }
        let path = "/" + parts.joined(separator: "/")
        return whole.hasSuffix("/") && path != "/" ? path + "/" : path
    }

    /// Windows named +Errors and the like hold output, not files.
    static func isOutput(_ name: String) -> Bool {
        let last = name.split(separator: "/", omittingEmptySubsequences: false).last ?? ""
        return last.hasPrefix("+") || last.hasPrefix("-")
    }

    static func isErrors(_ name: String) -> Bool { name.hasSuffix("+Errors") }
}

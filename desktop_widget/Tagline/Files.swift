// Files — reading and writing text as it is on disk, and folders as columns of names.

import Foundation

/// A file's text and what's needed to write it back the way it came.
struct FileText {
    var text: String
    var encoding = String.Encoding.utf8
    var byteOrderMark = false
    var modified: Date?

    static let largest = 50 << 20

    enum Problem: Error { case binary, tooBig }

    init(text: String) { self.text = text }

    init(path: String) throws {
        let attributes = try FileManager.default.attributesOfItem(atPath: Self.real(path))
        guard attributes[.type] as? FileAttributeType == .typeRegular else { throw Problem.binary }
        guard (attributes[.size] as? Int ?? 0) <= Self.largest else { throw Problem.tooBig }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        modified = attributes[.modificationDate] as? Date
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]),
           let text = String(data: data, encoding: .utf16) {
            self.text = text
            encoding = .utf16
            return
        }
        guard !data.prefix(8192).contains(0) else { throw Problem.binary }
        byteOrderMark = data.starts(with: [0xEF, 0xBB, 0xBF])
        if let text = String(data: byteOrderMark ? data.dropFirst(3) : data, encoding: .utf8) {
            self.text = text
        } else if let text = String(data: data, encoding: .windowsCP1252) {
            self.text = text
            encoding = .windowsCP1252
        } else {
            // Latin-1 reads any bytes at all.
            text = String(decoding: data.map { UInt16($0) }, as: UTF16.self)
            encoding = .isoLatin1
        }
    }

    /// Writes the text, through a link to the file it points at, and keeps the file's
    /// permissions. Text the old encoding can't hold is written as UTF-8 instead.
    mutating func write(to path: String) throws {
        let real = Self.real(path)
        let permissions = try? FileManager.default.attributesOfItem(atPath: real)[.posixPermissions]
        var data = Data(text.utf8)
        if encoding != .utf8 {
            if let old = text.data(using: encoding) { data = old } else { encoding = .utf8 }
        }
        if byteOrderMark, encoding == .utf8 { data = Data([0xEF, 0xBB, 0xBF]) + data }
        try data.write(to: URL(fileURLWithPath: real), options: .atomic)
        if let permissions { try? FileManager.default.setAttributes([.posixPermissions: permissions], ofItemAtPath: real) }
        modified = Self.modified(path)
    }

    /// The file a path leads to once any links are followed.
    private static func real(_ path: String) -> String {
        guard let found = realpath(path, nil) else { return path }
        defer { free(found) }
        return String(cString: found)
    }

    static func modified(_ path: String) -> Date? {
        let real = Self.real(path)
        return (try? FileManager.default.attributesOfItem(atPath: real))?[.modificationDate] as? Date
    }
}

enum Folder {
    static func isFolder(_ path: String) -> Bool {
        var folder: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &folder) && folder.boolValue
    }

    /// The names in a folder, with a slash after each folder's. Names starting with a dot
    /// are left out unless asked for.
    static func names(in path: String, hidden: Bool = false) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: path)
            .filter { hidden || !$0.hasPrefix(".") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { isFolder((path as NSString).appendingPathComponent($0)) ? $0 + "/" : $0 }
    }

    /// The names in as many columns as fit, reading down, lined up with tabs so it works
    /// in a proportional font. `measure` gives a name's width.
    static func columns(_ names: [String], width: Double, tab: Double, measure: (String) -> Double) -> String {
        guard !names.isEmpty else { return "" }
        let widths = names.map(measure)
        // A column is a whole number of tabs, with some air after the widest name.
        let column = ((widths.max()! + tab / 2) / tab).rounded(.up) * tab
        let across = max(1, Int(width / column))
        let rows = (names.count + across - 1) / across
        return (0..<rows).map { row in
            var line = ""
            for index in stride(from: row, to: names.count, by: rows) {
                line += names[index]
                guard index + rows < names.count else { break }
                line += String(repeating: "\t", count: max(1, Int(((column - widths[index]) / tab).rounded(.up))))
            }
            return line + "\n"
        }.joined()
    }
}

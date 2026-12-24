// Session — the whole desk written to a file: the columns, windows and tags, and any text
// that isn't saved anywhere else. It's kept as you work and read back when the app opens,
// so quitting loses nothing. Dump and Load do the same with a file of your choosing.
// Reading one back never runs anything, so a win window comes back without its shell.

import AppKit

struct Session: Codable {
    struct Window: Codable {
        var name: String
        var tag: String
        var size: Double
        var start: Int
        var length: Int
        var fixed: Bool
        var tab: Int
        var indents: Bool
        /// Which text it shows, counting them from 0; copies made with Zerox have the same.
        var buffer: Int
        /// The text, where it's not the same as the file's.
        var text: String?
        /// The file it was read from, if any, and that file's date then.
        var file: String?
        var modified: Date?
    }

    struct Column: Codable {
        var tag: String
        var size: Double
        var windows: [Window]
    }

    var tag: String
    var columns: [Column]

    static let dumpPath = Names.home + "/tagline.dump"
    static let path: String = {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Tagline")
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        return support.appendingPathComponent("session.json").path
    }()

    /// Output windows keep only their end.
    fileprivate static let mostOutput = 100_000

    func write(to path: String) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        // Unsaved text may be private, so only you can read it.
        try encoder.encode(self).write(to: URL(fileURLWithPath: path), options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
    }

    init(path: String) throws {
        self = try JSONDecoder().decode(Session.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
    }

    init(tag: String, columns: [Column]) { (self.tag, self.columns) = (tag, columns) }
}

extension Desk {
    var session: Session {
        // Without the names of commands that are running now.
        let names = running.map { $0.name + " " }.joined()
        let tag = tagView.string.hasPrefix(names) ? String(tagView.string.dropFirst(names.count)) : tagView.string
        let numbers = Dictionary(uniqueKeysWithValues: buffers.enumerated().map { (ObjectIdentifier($1), $0) })
        return Session(tag: tag, columns: columns.enumerated().map { index, column in
            Session.Column(tag: column.tagView.string, size: strip.sizes[index], windows: column.panes.enumerated().map { place, pane in
                let buffer = pane.buffer, selection = pane.body.selectedRange()
                var text: String?
                if !buffer.isFolder, buffer.dirty || buffer.filePath == nil { text = buffer.storage.string }
                if buffer.isOutput { text = text.map { String($0.suffix(Session.mostOutput)) } }
                return Session.Window(name: buffer.name, tag: pane.tagRest, size: column.strip.sizes[place],
                                      start: selection.location, length: selection.length, fixed: buffer.fixed, tab: buffer.tab,
                                      indents: buffer.indents, buffer: numbers[ObjectIdentifier(buffer)]!, text: text, file: buffer.filePath, modified: buffer.file.modified)
            })
        })
    }

    func restore(_ session: Session) {
        removeAll()
        strip = Strip()
        // One you've changed is yours to keep as it is.
        tagView.set(Desk.formerTags.contains(session.tag.trimmingCharacters(in: .whitespaces)) ? Desk.startingTag : session.tag)
        var problems = "", shared: [Int: Buffer] = [:], restored: [(PaneView, Session.Window)] = []
        for saved in session.columns {
            let column = ColumnView(desk: self, tag: saved.tag)
            restore(column, size: saved.size)
            for window in saved.windows {
                // Two windows on one text go back to sharing it.
                guard let buffer = shared[window.buffer] ?? buffer(for: window, problems: &problems) else { continue }
                shared[window.buffer] = buffer
                let pane = PaneView(buffer: buffer, desk: self, tagRest: window.tag)
                column.restore(pane, size: window.size)
                restored.append((pane, window))
            }
        }
        arrange()
        for column in columns { column.arrange() }
        for (pane, window) in restored {
            let length = pane.buffer.storage.length, start = min(max(0, window.start), length)
            pane.body.select(NSRange(location: start, length: min(max(0, window.length), length - start)))
        }
        for buffer in buffers { buffer.refresh() }
        report(problems)
    }

    private func buffer(for window: Session.Window, problems: inout String) -> Buffer? {
        let buffer = Buffer(name: window.name)
        buffer.fixed = window.fixed
        buffer.tab = min(max(window.tab, 1), 32)
        buffer.indents = window.indents
        // With text of its own, it's a window from New that hasn't had its name finished.
        if window.name.hasSuffix("/"), window.text == nil {
            guard let names = try? Folder.names(in: buffer.path) else {
                problems += "\(window.name): can't be read any more\n"
                return nil
            }
            buffer.listing = names
            return buffer
        }
        let file = window.file.flatMap { path in try? FileText(path: path) }
        if let text = window.text {
            buffer.fill(text)
            // Still marked as changed and, if the file has moved on too, Put will say so.
            if let file, let path = window.file { buffer.restore(saved: file, at: path, modified: window.modified) }
        } else if let file, let path = window.file {
            buffer.load(file, from: path)
        } else {
            problems += "\(window.name): can't be read any more\n"
            return nil
        }
        return buffer
    }

    func dump(to path: String) {
        do { try session.write(to: path) } catch { report("Dump: \(error.localizedDescription)\n") }
    }

    func load(from path: String) {
        let unsaved = buffers.filter(\.dirty).map { $0.name.isEmpty ? "an unnamed window" : $0.name }
        guard unsaved.isEmpty else {
            return report("Load: first save or close what has changes: \(unsaved.joined(separator: ", "))\n")
        }
        do { restore(try Session(path: path)) } catch { report("Load: \(Names.shown(path)): \(error.localizedDescription)\n") }
    }

    /// What it opens with the very first time: the guide beside your home folder.
    func startAfresh() {
        let left = addColumn(), right = addColumn()
        _ = left
        help()
        open(Names.home, in: right)
    }
}

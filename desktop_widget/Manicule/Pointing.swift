// Pointing — what's under a click: the command in a piece of code, or where a link leads.
// It only reads the text; what exists on disk is asked through a closure. Needs only
// Foundation, so it can be tested without a Mac.

import Foundation

enum Pointing {
    enum Spot: Equatable {
        case link(URL)
        /// A file or folder that exists, and a heading or an address (as in notes.md:27) in it.
        case file(String, heading: String?, address: String?)
        /// Somewhere in this text.
        case place(NSRange)
        /// A [[note]] with no file yet, and the name to make it under.
        case newNote(String)
        /// A link to something that isn't there, and what to say about it.
        case missing(String)
    }

    private static func make(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: .anchorsMatchLines)
    }

    // The address may hold a pair of brackets, as Wikipedia's do.
    private static let link = make("!?\\[[^\\]\\n]*\\]\\(((?:[^()\\n]++|\\([^()\\n]*\\))*)\\)")
    private static let note = make("\\[\\[([^\\]\\n|]+)(?:\\|[^\\]\\n]*)?\\]\\]")
    private static let reference = make("\\[([^\\]\\n]+)\\](?:\\[([^\\]\\n]*)\\])?")
    private static let definition = make("^ {0,3}\\[([^\\]\\n]+)\\]:[ \\t]*(\\S*)")

    // MARK: - Commands

    /// The command at an index: a code span's text, or the line of a code block with any
    /// lines a backslash joins to it. Nil in ordinary prose. `onText` is false for a click
    /// past the end of a line, which can only mean a code block's.
    static func command(at index: Int, onText: Bool = true, in text: String) -> String? {
        let ns = text as NSString
        guard index <= ns.length else { return nil }
        if let block = Fences(text).blocks.first(where: { NSLocationInRange(index, $0.range) }) {
            guard !block.fences.contains(where: { NSLocationInRange(index, $0) }) else { return nil }
            func joined(_ line: NSRange) -> Bool { contents(line, in: ns).hasSuffix("\\") }
            func isCode(_ line: NSRange) -> Bool {
                line.length > 0 && NSLocationInRange(line.location, block.range)
                    && !block.fences.contains { NSLocationInRange(line.location, $0) }
            }
            func before(_ line: NSRange) -> NSRange {
                line.location > 0 ? ns.lineRange(for: NSRange(location: line.location - 1, length: 0)) : NSRange()
            }
            var line = ns.lineRange(for: NSRange(location: index, length: 0))
            while isCode(before(line)), joined(before(line)) { line = before(line) }
            var command = contents(line, in: ns).trimmingCharacters(in: .whitespaces)
            // The prompt a written-out session shows.
            if command.hasPrefix("$ ") || command.hasPrefix("% ") { command = String(command.dropFirst(2)) }
            while command.hasSuffix("\\") {
                command = String(command.dropLast()).trimmingCharacters(in: .whitespaces)
                // At the end of the text, the line there would be this one again.
                guard NSMaxRange(line) < ns.length else { break }
                line = ns.lineRange(for: NSRange(location: NSMaxRange(line), length: 0))
                guard isCode(line) else { break }
                command += " " + contents(line, in: ns).trimmingCharacters(in: .whitespaces)
            }
            command = command.trimmingCharacters(in: .whitespaces)
            return command.isEmpty ? nil : command
        }
        guard onText, let span = match(Rules.code, at: index, in: ns) else { return nil }
        let ticks = span.range(at: 1).length
        let command = ns.substring(with: NSRange(location: span.range.location + ticks, length: span.range.length - 2 * ticks))
            .trimmingCharacters(in: .whitespaces)
        return command.isEmpty ? nil : command
    }

    private static func contents(_ line: NSRange, in ns: NSString) -> String {
        ns.substring(with: line).trimmingCharacters(in: .newlines)
    }

    // MARK: - Links

    /// Where the link, note or file name at an index leads, or nil if there isn't one.
    /// `resolve` gives the whole path of a file name if there's such a file.
    static func target(at index: Int, in text: String, resolve: (String) -> String?) -> Spot? {
        let ns = text as NSString
        guard index < ns.length else { return nil }
        let isCode = match(Rules.code, at: index, in: ns) != nil
            || Fences(text).blocks.contains { NSLocationInRange(index, $0.range) }
        if !isCode {
            if let found = match(link, at: index, in: ns) {
                return follow(address(ns.substring(with: found.range(at: 1))), in: text, resolve: resolve)
            }
            if let found = match(note, at: index, in: ns) {
                let name = ns.substring(with: found.range(at: 1)).trimmingCharacters(in: .whitespaces)
                let spot = follow(name, in: text, resolve: resolve)
                if case .missing? = spot, let new = newNote(name) { return .newNote(new) }
                return spot
            }
            if let found = match(reference, at: index, in: ns), let spot = defined(found, in: text, resolve: resolve) { return spot }
        }
        switch Plumb.target(at: index, in: ns, resolve: resolve)?.0 {
        case .link(let url)?: return .link(url)
        case .file(let path, let address)?: return .file(path, heading: nil, address: address)
        default: return nil
        }
    }

    /// The file a note would be made as, or nil if the link is to a heading here or to some
    /// other kind of file, such as [[plan.png]].
    private static func newNote(_ name: String) -> String? {
        let file = String(name.prefix { $0 != "#" }).trimmingCharacters(in: .whitespaces)
        guard !file.isEmpty, !file.hasSuffix("/") else { return nil }
        if file.lowercased().hasSuffix(".md") { return file }
        let isOther = file.range(of: "\\.(?=[A-Za-z0-9]*[A-Za-z])[A-Za-z0-9]{1,5}$", options: .regularExpression) != nil
        return isOther ? nil : file + ".md"
    }

    /// A link's address without the title after it or the angle brackets around it.
    private static func address(_ inside: String) -> String {
        let inside = inside.trimmingCharacters(in: .whitespaces)
        if inside.hasPrefix("<"), let end = inside.firstIndex(of: ">") { return String(inside[inside.index(after: inside.startIndex)..<end]) }
        return inside.replacingOccurrences(of: "\\s+(\"[^\"]*\"|'[^']*'|\\([^)]*\\))$", with: "", options: .regularExpression)
    }

    /// [text][name], [name][] or [name], where a line somewhere says [name]: address. A
    /// footnote's mark leads to the note.
    private static func defined(_ found: NSTextCheckingResult, in text: String, resolve: (String) -> String?) -> Spot? {
        let ns = text as NSString
        var name = found.range(at: 2).location == NSNotFound ? "" : ns.substring(with: found.range(at: 2))
        if name.isEmpty { name = ns.substring(with: found.range(at: 1)) }
        let fences = Fences(text)
        let all = definition.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard let line = all.first(where: { line in
            ns.substring(with: line.range(at: 1)).caseInsensitiveCompare(name) == .orderedSame
                && !fences.blocks.contains { NSLocationInRange(line.range.location, $0.range) }
        }) else { return nil }
        if name.hasPrefix("^") { return .place(ns.paragraphRange(for: line.range)) }
        return follow(address(ns.substring(with: line.range(at: 2))), in: text, resolve: resolve)
    }

    private static func follow(_ address: String, in text: String, resolve: (String) -> String?) -> Spot? {
        guard !address.isEmpty else { return nil }
        if address.hasPrefix("#") {
            return heading(String(address.dropFirst()), in: text).map(Spot.place) ?? .missing("There's no heading for \(address)")
        }
        let isWeb = address.range(of: "^(https?|mailto):", options: [.regularExpression, .caseInsensitive]) != nil
        if !isWeb, let file = file(address, resolve: resolve) { return file }
        // Two letters at least, as one would be a drive.
        if address.range(of: "^[A-Za-z][A-Za-z0-9+.-]+:", options: .regularExpression) != nil,
           !address.lowercased().hasPrefix("file:"),
           let url = URL(string: address) ?? address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed).flatMap(URL.init(string:)) {
            return .link(url)
        }
        return .missing("There's no file \(address)")
    }

    private static func file(_ address: String, resolve: (String) -> String?) -> Spot? {
        var address = address
        if address.lowercased().hasPrefix("file://"), let url = URL(string: address) {
            address = url.path + (url.fragment.map { "#" + $0 } ?? "")
        }
        func found(_ name: String) -> String? {
            guard !name.isEmpty else { return nil }
            // Notes often link to each other without the .md.
            for name in [name, name.removingPercentEncoding ?? name] {
                if let path = resolve(name) ?? resolve(name + ".md") { return path }
            }
            return nil
        }
        if let path = found(address) { return .file(path, heading: nil, address: nil) }
        if let hash = address.firstIndex(of: "#"), let path = found(String(address[..<hash])) {
            return .file(path, heading: String(address[address.index(after: hash)...]), address: nil)
        }
        if case .file(let path, let place)? = Plumb.target(of: address, resolve: found) {
            return .file(path, heading: nil, address: place)
        }
        return nil
    }

    // MARK: - Headings

    /// The heading a #link means, by the name GitHub would give it or as it's written.
    static func heading(_ name: String, in text: String) -> NSRange? {
        let ns = text as NSString
        let wanted = slug(name.removingPercentEncoding ?? name)
        let fences = Fences(text)
        var seen: [String: Int] = [:], result: NSRange?
        Rules.heading.enumerateMatches(in: text, range: NSRange(location: 0, length: ns.length)) { m, _, stop in
            guard let m, !fences.blocks.contains(where: { NSLocationInRange(m.range.location, $0.range) }) else { return }
            let marks = NSMaxRange(m.range(at: 1))
            let title = ns.substring(with: NSRange(location: marks, length: NSMaxRange(m.range) - marks))
                .replacingOccurrences(of: "\\s+#+\\s*$", with: "", options: .regularExpression)
            let base = slug(title), count = seen[base, default: 0]
            seen[base] = count + 1
            // The second heading of the same name is name-1.
            if (count == 0 ? base : "\(base)-\(count)") == wanted {
                result = m.range
                stop.pointee = true
            }
        }
        return result
    }

    static func slug(_ title: String) -> String {
        let plain = title.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "!?\\[([^\\]]*)\\]\\([^)]*\\)", with: "$1", options: .regularExpression)
        return String(plain.lowercased().compactMap { c in
            c == " " ? "-" : c.isLetter || c.isNumber || c == "-" || c == "_" ? c : nil
        })
    }

    /// The match around an index, looking only at its line.
    private static func match(_ expression: NSRegularExpression, at index: Int, in ns: NSString) -> NSTextCheckingResult? {
        let line = ns.lineRange(for: NSRange(location: min(index, ns.length), length: 0))
        return expression.matches(in: ns as String, range: line).first { NSLocationInRange(index, $0.range) }
    }
}

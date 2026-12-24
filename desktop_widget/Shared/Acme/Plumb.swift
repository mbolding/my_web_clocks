// Plumb — works out what a click with button 2 or 3 is pointing at. Swept text is taken as
// it is; a bare click grows to the command, file name, address, link or word around it.
// It only reads the text: what exists on disk is asked through a closure.

import Foundation

/// What button 3 found under the pointer.
enum Target: Equatable {
    case link(URL)
    /// A path that exists, and where in it to go.
    case file(String, address: String?)
    /// An address in this window's own text.
    case address(String)
    case text(String)
}

enum Plumb {
    private static let fileCharacters = "\\p{L}\\p{M}\\p{N}_.\\-+/~@%"
    private static let addressCharacters = "0-9#$.,;+\\-:"

    private static func expression(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern)
    }

    private static let command = expression("[\(fileCharacters)<|>]+")
    private static let unbroken = expression("\\S+")
    private static let word = expression("[\\p{L}\\p{M}\\p{N}_]+")
    private static let link = expression("(?:https?://|mailto:)[^\\s<>\"'`\\[\\]{}|\\\\]+")
    private static let traceback = expression("File \"([^\"]+)\", line ([0-9]+)")
    private static let include = expression("<([^<>\\s]+)>")
    private static let file = expression("[\(fileCharacters)]+(?::[\(addressCharacters)]+)?")
    private static let place = expression(":[\(addressCharacters)]+")

    // MARK: - Button 2

    /// The command around a click: letters, digits and what else a file name holds, and
    /// the <, | or > in front of a pipe. A sum is taken whole, since the answer to part of
    /// one, like the 2+2 in 2+2*3, would look like the answer to all of it.
    static func command(at index: Int, in text: NSString) -> NSRange? {
        if let run = match(unbroken, at: index, in: text)?.range, Sum.answer(text.substring(with: run)) != nil { return run }
        return match(command, at: index, in: text)?.range
    }

    static func word(at index: Int, in text: NSString) -> NSRange? {
        match(word, at: index, in: text)?.range
    }

    // MARK: - Button 3

    /// What text someone swept, or had selected, points at.
    static func target(of text: String, resolve: (String) -> String?) -> Target? {
        guard !text.isEmpty else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .text(text) }
        if trimmed.hasPrefix(":"), trimmed.count > 1 { return .address(String(trimmed.dropFirst())) }
        let all = NSRange(location: 0, length: (trimmed as NSString).length)
        if link.firstMatch(in: trimmed, range: all)?.range == all, let url = URL(string: trimmed) { return .link(url) }
        return fileTarget(trimmed, resolve: resolve) ?? .text(text)
    }

    /// What a bare click points at, and the text it grew to. In a folder's window
    /// (`listing`) an entry is everything between the tabs, spaces and all.
    static func target(at index: Int, in text: NSString, listing: Bool = false,
                       resolve: (String) -> String?) -> (Target, NSRange)? {
        if listing, let entry = entry(at: index, in: text),
           let path = resolve(text.substring(with: entry)) {
            return (.file(path, address: nil), entry)
        }
        if let found = match(link, at: index, in: text) {
            // Punctuation after a link is more likely the sentence's than the link's.
            var range = found.range
            while range.length > 0, ".,;:!?)".contains(Character(text.substring(with: NSRange(location: range.upperBound - 1, length: 1)))) {
                // But a closing bracket belongs to it if the opening one does.
                let link = text.substring(with: range)
                if link.hasSuffix(")"), link.filter({ $0 == "(" }).count >= link.filter({ $0 == ")" }).count { break }
                range.length -= 1
            }
            if let url = URL(string: text.substring(with: range)) { return (.link(url), range) }
        }
        if let found = match(traceback, at: index, in: text),
           let path = resolve(text.substring(with: found.range(at: 1))) {
            return (.file(path, address: text.substring(with: found.range(at: 2))), found.range)
        }
        if let found = match(include, at: index, in: text) {
            let name = text.substring(with: found.range(at: 1))
            for folder in ["", "/usr/include/", "/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/usr/include/"] {
                if let path = resolve(folder + name) { return (.file(path, address: nil), found.range) }
            }
        }
        if let found = match(file, at: index, in: text)?.range,
           let target = fileTarget(text.substring(with: found), resolve: resolve) {
            return (target, found)
        }
        // An address by itself, like :27, but not the colon inside something else.
        if let found = match(place, at: index, in: text)?.range,
           found.location == 0 || match(word, at: found.location - 1, in: text, touching: false) == nil {
            let address = trimmedAddress(text.substring(with: NSRange(location: found.location + 1, length: found.length - 1)))
            if !address.isEmpty { return (.address(address), found) }
        }
        guard let word = word(at: index, in: text) else { return nil }
        return (.text(text.substring(with: word)), word)
    }

    /// name, name:27, or name:27:5: with whatever punctuation follows, if there's such a file.
    private static func fileTarget(_ text: String, resolve: (String) -> String?) -> Target? {
        if let path = resolve(text) { return .file(path, address: nil) }
        if let colon = text.firstIndex(of: ":") {
            let name = String(text[..<colon]), rest = String(text[text.index(after: colon)...])
            if let path = resolve(name) {
                let address = trimmedAddress(rest)
                return .file(path, address: address.isEmpty ? nil : address)
            }
            return nil
        }
        // The full stop at the end of a sentence.
        let bare = text.replacingOccurrences(of: "[.,]+$", with: "", options: .regularExpression)
        guard bare != text, !bare.isEmpty, let path = resolve(bare) else { return nil }
        return .file(path, address: nil)
    }

    /// The address without the column a compiler puts after the line, as in 27:5:, or
    /// punctuation left hanging. A search is left as it is, colons and all.
    private static func trimmedAddress(_ text: String) -> String {
        if text.contains("/") || text.contains("?") { return text }
        let line = text.prefix { $0 != ":" }
        return line.replacingOccurrences(of: "[.,;+\\-]+$", with: "", options: .regularExpression)
    }

    private static func entry(at index: Int, in text: NSString) -> NSRange? {
        let line = NSRange(location: Lines.start(from: index, in: text), length: 0)
        let whole = Lines.whole(line, in: text)
        var place = whole.location
        for piece in text.substring(with: whole).components(separatedBy: CharacterSet(charactersIn: "\t\n")) {
            let range = NSRange(location: place, length: (piece as NSString).length)
            if range.length > 0, index >= range.location, index <= range.upperBound { return range }
            place = range.upperBound + 1
        }
        return nil
    }

    /// The match around an index, looking only at its line. The end of a match counts as
    /// inside it, since a click on the right half of a letter lands after it.
    private static func match(_ expression: NSRegularExpression, at index: Int, in text: NSString,
                              touching: Bool = true) -> NSTextCheckingResult? {
        let start = Lines.start(from: index, in: text), end = Lines.end(from: index, in: text)
        let found = expression.matches(in: text as String, options: Search.bounds,
                                       range: NSRange(location: start, length: end - start))
        return found.first { NSLocationInRange(index, $0.range) }
            ?? (touching ? found.first { $0.range.upperBound == index } : nil)
    }

    // MARK: - Double click

    /// What a double click selects: what's inside a bracket or quote if it's just inside
    /// one, the whole line at either end of it, or else the word.
    static func doubleClick(at index: Int, in text: NSString) -> NSRange {
        let pairs: [(unichar, unichar)] = [("(", ")"), ("[", "]"), ("{", "}"), ("<", ">"), ("\"", "\""), ("'", "'"), ("`", "`")]
            .map { (($0 as NSString).character(at: 0), ($1 as NSString).character(at: 0)) }
        if index > 0, let (open, close) = pairs.first(where: { $0.0 == text.character(at: index - 1) }) {
            if let end = closing(open, close, from: index, step: 1, in: text) {
                return NSRange(location: index, length: end - index)
            }
        }
        if index < text.length, let (open, close) = pairs.first(where: { $0.1 == text.character(at: index) }) {
            if let start = closing(close, open, from: index - 1, step: -1, in: text) {
                return NSRange(location: start + 1, length: index - start - 1)
            }
        }
        let line = Lines.whole(NSRange(location: index, length: 0), in: text)
        let atEnd = index == text.length || text.character(at: index) == 10
        if index == line.location || atEnd, word(at: index, in: text) == nil || index == line.location && atEnd { return line }
        return word(at: index, in: text) ?? NSRange(location: index, length: 0)
    }

    private static func closing(_ open: unichar, _ close: unichar, from: Int, step: Int, in text: NSString) -> Int? {
        var depth = 1, place = from
        while place >= 0, place < text.length {
            let c = text.character(at: place)
            if c == close { depth -= 1 } else if c == open { depth += 1 }
            if depth == 0 { return place }
            // Quotes pair up within a line; an apostrophe shouldn't select half the file.
            if open == close, c == 10 { return nil }
            place += step
        }
        return nil
    }
}

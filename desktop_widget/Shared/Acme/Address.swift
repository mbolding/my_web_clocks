// Address — sam's addresses, which say where in a text something is: a line (27), a
// character (#100), a search (/regexp/ forward, ?regexp? backward), the current selection
// (.), the end ($), any of these moved on or back (+ and -), and a span between two (a,b, or
// a;b to work out b from where a landed). They come after a colon, as in file.c:27, and in
// front of Edit's commands. Characters are counted in UTF-16 units, as AppKit counts them.

import Foundation

struct EditError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

indirect enum Address {
    case dot
    case end
    case line(Int)
    case character(Int)
    case search(String, backward: Bool)
    /// `move` counted from where `from` ends, or back from where it starts.
    case offset(from: Address, move: Address, back: Bool)
    case span(Address?, Address?, resetsDot: Bool)

    /// Where the address is in a text, given what's selected.
    func evaluate(in text: NSString, dot: NSRange) throws -> NSRange {
        switch self {
        case .dot: return dot
        case .end: return NSRange(location: text.length, length: 0)
        case .line(let number): return try Lines.range(of: number, in: text)
        case .character(let offset):
            guard offset <= text.length else { throw EditError("address out of range") }
            return NSRange(location: offset, length: 0)
        case .search(let pattern, let backward):
            return try Search.regex(pattern, in: text, from: dot, backward: backward)
        case .offset(let from, let move, let back):
            let base = try from.evaluate(in: text, dot: dot)
            return try move.relative(to: base, back: back, in: text)
        case .span(let first, let second, let resetsDot):
            let start = try first?.evaluate(in: text, dot: dot) ?? NSRange(location: 0, length: 0)
            let end = try second?.evaluate(in: text, dot: resetsDot ? start : dot)
                ?? NSRange(location: text.length, length: 0)
            guard start.location <= end.upperBound else { throw EditError("addresses out of order") }
            return NSRange(location: start.location, length: end.upperBound - start.location)
        }
    }

    private func relative(to base: NSRange, back: Bool, in text: NSString) throws -> NSRange {
        switch self {
        case .line(let count):
            return try Lines.moved(from: base, by: back ? -count : count, in: text)
        case .character(let count):
            let place = back ? base.location - count : base.upperBound + count
            guard place >= 0, place <= text.length else { throw EditError("address out of range") }
            return NSRange(location: place, length: 0)
        case .search(let pattern, let backward):
            return try Search.regex(pattern, in: text, from: base, backward: backward != back)
        default:
            throw EditError("bad address")
        }
    }
}

enum Lines {
    private static let newline: unichar = 10

    /// Line `number`, counted from 1 and with its newline; line 0 is the very start.
    static func range(of number: Int, in text: NSString) throws -> NSRange {
        if number == 0 { return NSRange(location: 0, length: 0) }
        return try moved(from: NSRange(location: 0, length: 0), by: number, in: text)
    }

    /// The line `count` on from the end of a range or, if negative, back from its start.
    /// Moving on 1 from the middle of a line gives the next line, and from the start of one
    /// gives that line; 0 is the whole lines the range touches.
    static func moved(from base: NSRange, by count: Int, in text: NSString) throws -> NSRange {
        if count == 0 { return whole(base, in: text) }
        if count > 0 {
            var start = base.upperBound
            if start > 0, text.character(at: start - 1) != newline { start = end(from: start, in: text) }
            for _ in 1..<count {
                guard start < text.length else { throw EditError("address out of range") }
                start = end(from: start, in: text)
            }
            // The line after the last newline exists, empty, but nothing comes after it.
            guard start < text.length || start == 0 || text.character(at: start - 1) == newline else {
                throw EditError("address out of range")
            }
            return NSRange(location: start, length: end(from: start, in: text) - start)
        }
        var start = self.start(from: base.location, in: text)
        for _ in 0 ..< -count {
            guard start > 0 else { throw EditError("address out of range") }
            start = self.start(from: start - 1, in: text)
        }
        return NSRange(location: start, length: end(from: start, in: text) - start)
    }

    /// The start of the line an offset is on.
    static func start(from offset: Int, in text: NSString) -> Int {
        let before = text.range(of: "\n", options: [.backwards, .literal], range: NSRange(location: 0, length: offset))
        return before.location == NSNotFound ? 0 : before.upperBound
    }

    /// Just past the newline that ends the line an offset is on.
    static func end(from offset: Int, in text: NSString) -> Int {
        let after = text.range(of: "\n", options: .literal, range: NSRange(location: offset, length: text.length - offset))
        return after.location == NSNotFound ? text.length : after.upperBound
    }

    /// A range grown to whole lines, without taking in the next line when it ends at a line's start.
    static func whole(_ range: NSRange, in text: NSString) -> NSRange {
        let first = start(from: range.location, in: text)
        if range.length > 0, text.character(at: range.upperBound - 1) == newline {
            return NSRange(location: first, length: range.upperBound - first)
        }
        return NSRange(location: first, length: end(from: range.upperBound, in: text) - first)
    }

    /// The line number an offset is on, counted from 1.
    static func number(at offset: Int, in text: NSString) -> Int {
        var number = 1, place = 0
        while true {
            let next = text.range(of: "\n", options: .literal, range: NSRange(location: place, length: offset - place))
            guard next.location != NSNotFound else { return number }
            number += 1
            place = next.upperBound
        }
    }
}

enum Search {
    static func expression(_ pattern: String) throws -> NSRegularExpression {
        guard !pattern.isEmpty else { throw EditError("no regular expression") }
        do {
            return try NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines, .useUnixLineSeparators])
        } catch {
            throw EditError("bad regular expression: \(pattern)")
        }
    }

    /// Lets ^ and $ see the text around a range, so they match only at real line ends.
    static let bounds: NSRegularExpression.MatchingOptions = [.withoutAnchoringBounds, .withTransparentBounds]

    /// The next match after a range, or the last one before it, going round the end of the
    /// text to the other side.
    static func regex(_ pattern: String, in text: NSString, from dot: NSRange, backward: Bool) throws -> NSRange {
        let expression = try expression(pattern)
        let string = text as String
        func first(_ range: NSRange) -> NSRange? {
            var found: NSRange?
            expression.enumerateMatches(in: string, options: bounds, range: range) { match, _, stop in
                // An empty match where the search starts would never move on.
                guard let match, match.range != NSRange(location: dot.upperBound, length: 0) else { return }
                found = match.range
                stop.pointee = true
            }
            return found
        }
        func last(_ range: NSRange) -> NSRange? {
            expression.matches(in: string, options: bounds, range: range)
                .last { $0.range != NSRange(location: dot.location, length: 0) }?.range
        }
        let all = NSRange(location: 0, length: text.length)
        let found = backward
            ? last(NSRange(location: 0, length: dot.location)) ?? last(all)
            : first(NSRange(location: dot.upperBound, length: text.length - dot.upperBound)) ?? first(all)
        guard let found else { throw EditError("no match for \(pattern)") }
        return found
    }

    /// The same for plain text rather than a pattern. Nil if it isn't there at all.
    static func literal(_ wanted: String, in text: NSString, from dot: NSRange, backward: Bool) -> NSRange? {
        guard !wanted.isEmpty else { return nil }
        let all = NSRange(location: 0, length: text.length)
        let near = backward ? NSRange(location: 0, length: dot.location)
            : NSRange(location: dot.upperBound, length: text.length - dot.upperBound)
        for range in [near, all] {
            let found = text.range(of: wanted, options: backward ? [.literal, .backwards] : .literal, range: range)
            if found.location != NSNotFound { return found }
        }
        return nil
    }
}

/// Reads a command or address a character at a time.
struct Reader {
    private let characters: [Unicode.Scalar]
    private(set) var place = 0

    init(_ text: String) { characters = Array(text.unicodeScalars) }

    var peek: Unicode.Scalar? { place < characters.count ? characters[place] : nil }
    var atEnd: Bool { place >= characters.count }

    @discardableResult
    mutating func next() -> Unicode.Scalar? {
        guard let character = peek else { return nil }
        place += 1
        return character
    }

    mutating func skipBlanks() {
        while let c = peek, c == " " || c == "\t" { place += 1 }
    }

    mutating func number() -> Int? {
        var digits = ""
        while let c = peek, ("0"..."9").contains(c) { digits.unicodeScalars.append(c); place += 1 }
        return Int(digits)
    }

    /// The rest of the line, taking its newline too.
    mutating func line() -> String {
        var line = String.UnicodeScalarView()
        while let c = next(), c != "\n" { line.append(c) }
        return String(line)
    }

    /// Up to the next `delimiter`, which is taken too; the end of the line will do instead.
    /// A backslash in front of the delimiter stands for the delimiter itself, and any other
    /// backslash is left for whoever reads the text.
    mutating func delimited(by delimiter: Unicode.Scalar) -> String {
        var text = String.UnicodeScalarView()
        while let c = peek, c != "\n" {
            place += 1
            if c == delimiter { break }
            if c == "\\", let escaped = peek, escaped != "\n" {
                place += 1
                if escaped != delimiter { text.append(c) }
                text.append(escaped)
            } else {
                text.append(c)
            }
        }
        return String(text)
    }

    // MARK: - Addresses

    /// An address, or nil if there isn't one here.
    mutating func address() throws -> Address? {
        let first = try simpleAddress()
        skipBlanks()
        guard let c = peek, c == "," || c == ";" else { return first }
        place += 1
        return .span(first, try address(), resetsDot: c == ";")
    }

    private mutating func simpleAddress() throws -> Address? {
        var address = try term()
        while true {
            skipBlanks()
            guard let c = peek else { return address }
            if c == "+" || c == "-" {
                place += 1
                skipBlanks()
                let move = try term() ?? .line(1)
                address = .offset(from: address ?? .dot, move: move, back: c == "-")
            } else if let from = address, let move = try term() {
                // Two side by side, as in 10/regexp/, are as if joined by a plus.
                address = .offset(from: from, move: move, back: false)
            } else {
                return address
            }
        }
    }

    private mutating func term() throws -> Address? {
        skipBlanks()
        guard let c = peek else { return nil }
        switch c {
        case "0"..."9":
            guard let line = number() else { throw EditError("bad address") }
            return .line(line)
        case "#":
            place += 1
            return .character(number() ?? 1)
        case ".":
            place += 1
            return .dot
        case "$":
            place += 1
            return .end
        case "/", "?":
            place += 1
            return .search(delimited(by: c), backward: c == "?")
        default:
            return nil
        }
    }
}

extension Address {
    /// Reads a whole string as an address; throws if any of it isn't one.
    init(_ text: String) throws {
        var reader = Reader(text)
        guard let address = try reader.address() else { throw EditError("bad address: \(text)") }
        reader.skipBlanks()
        guard reader.atEnd else { throw EditError("bad address: \(text)") }
        self = address
    }
}

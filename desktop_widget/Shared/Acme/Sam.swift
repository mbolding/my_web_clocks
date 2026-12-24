// Sam — the language of the Edit command, after the sam editor's: an address, then a
// command that works on what it finds. Every command in one Edit reads the text as it was
// when it started; the changes are collected on the way and all made together at the end,
// so they can't trip over each other. x, y, g and v take another command to run, which is
// where the power is: ,x/colour/c/color/ changes every "colour" in the file.
//
//   a/text/  i/text/  c/text/    append after, insert before, or change to the text
//   d                            delete
//   s/regexp/text/               substitute; s3/…/ the third match, s/…/…/g them all
//   m address, t address         move or copy to after the address
//   x/regexp/ command            run the command on every match (every line with no regexp)
//   y/regexp/ command            run it on what lies between the matches
//   g/regexp/ command, v         run it only if there is, or isn't, a match
//   |cmd  <cmd  >cmd             pipe through a shell command, replace with, or send to one
//   p   =   =#                   print the text, its line number, or its character number
//   { }                          several commands on the same text, one to a line
//   u                            undo

import Foundation

struct SamCommand {
    indirect enum Action {
        case select
        case append(String), insert(String), change(String)
        case delete
        case substitute(String, with: String, number: Int, all: Bool)
        case move(Address), copy(Address)
        case each(String?, SamCommand), between(String, SamCommand)
        case when(String, matches: Bool, SamCommand)
        case shell(Unicode.Scalar, String)
        case print
        case whereAmI(characters: Bool)
        case group([SamCommand])
        case undo
    }

    var address: Address?
    var action: Action
}

/// One replacement, in terms of the text before any were made.
struct TextChange: Equatable {
    var range: NSRange
    var text: String
}

struct SamResult {
    var changes: [TextChange] = []
    /// What to select afterwards, in terms of the text before the changes.
    var dot: NSRange
    var output = ""
    var undos = 0
}

enum Sam {
    /// Runs a shell command on some input and gives its output, for |, < and >.
    typealias Shell = (_ command: String, _ input: String?) throws -> String

    static func run(_ script: String, on text: NSString, dot: NSRange, name: String = "",
                    shell: @escaping Shell = { _, _ in throw EditError("no shell here") }) throws -> SamResult {
        var reader = Reader(script)
        let commands = try reader.commands(nested: false)
        var machine = Machine(text: text, name: name, shell: shell, result: SamResult(dot: dot))
        for command in commands { machine.result.dot = try machine.run(command, dot: machine.result.dot) }
        machine.result.changes = try inOrder(machine.result.changes)
        return machine.result
    }

    /// The changes from first to last; those at the same place stay in the order made.
    static func inOrder(_ changes: [TextChange]) throws -> [TextChange] {
        let sorted = changes.enumerated().sorted {
            ($0.element.range.location, $0.element.range.length == 0 ? 0 : 1, $0.offset)
                < ($1.element.range.location, $1.element.range.length == 0 ? 0 : 1, $1.offset)
        }.map(\.element)
        for (one, next) in zip(sorted, sorted.dropFirst()) where one.range.upperBound > next.range.location {
            throw EditError("changes overlap")
        }
        return sorted
    }

    /// All the changes as one: the stretch they cover and what it becomes, so they undo
    /// together. Expects them in order.
    static func combined(_ changes: [TextChange], in text: NSString) -> TextChange? {
        guard let first = changes.first, let last = changes.last else { return nil }
        let start = first.range.location, end = last.range.upperBound
        let result = NSMutableString(string: "")
        var place = start
        for change in changes {
            result.append(text.substring(with: NSRange(location: place, length: change.range.location - place)))
            result.append(change.text)
            place = change.range.upperBound
        }
        return TextChange(range: NSRange(location: start, length: end - start), text: result as String)
    }

    /// Where a range ends up once the changes are made, taking in text put at its edges.
    static func moved(_ range: NSRange, by changes: [TextChange]) -> NSRange {
        var start = range.location, end = range.upperBound
        for change in changes {
            let growth = (change.text as NSString).length - change.range.length
            if change.range.upperBound <= range.location, change.range.location < range.location { start += growth }
            if change.range.location <= range.upperBound { end += growth }
        }
        return NSRange(location: start, length: max(0, end - start))
    }

    /// Fills in & (all of the match), \1 to \9, \n and \t in a substitution.
    fileprivate static func fill(_ template: String, from match: NSTextCheckingResult, in text: NSString) -> String {
        var result = "", reader = Reader(template)
        func group(_ index: Int) -> String {
            guard index < match.numberOfRanges, match.range(at: index).location != NSNotFound else { return "" }
            return text.substring(with: match.range(at: index))
        }
        while let c = reader.next() {
            if c == "&" {
                result += group(0)
            } else if c == "\\", let escaped = reader.next() {
                if let digit = Int(String(escaped)), digit > 0 { result += group(digit) }
                else { result += unescaped(escaped) }
            } else {
                result.unicodeScalars.append(c)
            }
        }
        return result
    }

    /// Text for a, i and c, where only \n, \t and \\ mean anything.
    fileprivate static func plain(_ text: String) -> String {
        var result = "", reader = Reader(text)
        while let c = reader.next() {
            if c == "\\", let escaped = reader.next() { result += unescaped(escaped) }
            else { result.unicodeScalars.append(c) }
        }
        return result
    }

    private static func unescaped(_ c: Unicode.Scalar) -> String {
        switch c {
        case "n": "\n"
        case "t": "\t"
        case "\\", "&": String(c)
        default: "\\" + String(c)
        }
    }
}

private struct Machine {
    let text: NSString
    let name: String
    let shell: Sam.Shell
    var result: SamResult

    /// Runs a command and gives what it leaves selected.
    mutating func run(_ command: SamCommand, dot current: NSRange) throws -> NSRange {
        let dot = try command.address?.evaluate(in: text, dot: current) ?? current
        let start = NSRange(location: dot.location, length: 0)
        let end = NSRange(location: dot.upperBound, length: 0)

        switch command.action {
        case .select:
            return dot
        case .append(let new):
            change(end, to: new)
            return end
        case .insert(let new):
            change(start, to: new)
            return start
        case .change(let new):
            change(dot, to: new)
            return dot
        case .delete:
            change(dot, to: "")
            return dot
        case .substitute(let pattern, let template, let number, let all):
            let found = try matches(pattern, in: dot)
            guard found.count >= number else {
                // Quiet inside x and the rest; an error by itself, as nothing would happen.
                if depth == 0 { throw EditError("no substitution") }
                return dot
            }
            for match in all ? Array(found[(number - 1)...]) : [found[number - 1]] {
                change(match.range, to: Sam.fill(template, from: match, in: text))
            }
            return dot
        case .move(let address):
            let target = try address.evaluate(in: text, dot: dot)
            guard target.upperBound <= dot.location || target.upperBound >= dot.upperBound else {
                throw EditError("can't move text into itself")
            }
            change(dot, to: "")
            change(NSRange(location: target.upperBound, length: 0), to: text.substring(with: dot))
            return NSRange(location: target.upperBound, length: 0)
        case .copy(let address):
            let target = NSRange(location: try address.evaluate(in: text, dot: dot).upperBound, length: 0)
            change(target, to: text.substring(with: dot))
            return target
        case .each(let pattern, let inner):
            let pieces = try pattern.map { try matches($0, in: dot).map(\.range) } ?? lines(in: dot)
            return try loop(pieces, inner, otherwise: dot)
        case .between(let pattern, let inner):
            var pieces: [NSRange] = [], place = dot.location
            for match in try matches(pattern, in: dot) {
                pieces.append(NSRange(location: place, length: match.range.location - place))
                place = match.range.upperBound
            }
            pieces.append(NSRange(location: place, length: dot.upperBound - place))
            return try loop(pieces.filter { $0.length > 0 }, inner, otherwise: dot)
        case .when(let pattern, let wanted, let inner):
            let there = try Search.expression(pattern)
                .firstMatch(in: text as String, options: Search.bounds, range: dot) != nil
            return there == wanted ? try nested(inner, dot: dot) : dot
        case .shell(let kind, let line):
            let output = try shell(line, kind == "<" ? nil : text.substring(with: dot))
            if kind == ">" { result.output += output } else { change(dot, to: output) }
            return dot
        case .print:
            result.output += text.substring(with: dot)
            return dot
        case .whereAmI(let characters):
            result.output += name.isEmpty ? "" : name + ":"
            result.output += characters
                ? "#\(dot.location)" + (dot.length > 0 ? ",#\(dot.upperBound)" : "")
                : lineAddress(dot)
            result.output += "\n"
            return dot
        case .group(let commands):
            var last = dot
            for command in commands { last = try nested(command, dot: dot) }
            return last
        case .undo:
            result.undos += 1
            return dot
        }
    }

    private var depth = 0

    init(text: NSString, name: String, shell: @escaping Sam.Shell, result: SamResult) {
        (self.text, self.name, self.shell, self.result) = (text, name, shell, result)
    }

    private mutating func nested(_ command: SamCommand, dot: NSRange) throws -> NSRange {
        depth += 1
        defer { depth -= 1 }
        return try run(command, dot: dot)
    }

    private mutating func loop(_ pieces: [NSRange], _ command: SamCommand, otherwise dot: NSRange) throws -> NSRange {
        var last = dot
        for piece in pieces { last = try nested(command, dot: piece) }
        return last
    }

    private mutating func change(_ range: NSRange, to new: String) {
        guard range.length > 0 || !new.isEmpty else { return }
        result.changes.append(TextChange(range: range, text: new))
    }

    private func matches(_ pattern: String, in range: NSRange) throws -> [NSTextCheckingResult] {
        try Search.expression(pattern).matches(in: text as String, options: Search.bounds, range: range)
    }

    private func lines(in range: NSRange) -> [NSRange] {
        var pieces: [NSRange] = [], place = range.location
        while place < range.upperBound {
            let end = min(Lines.end(from: place, in: text), range.upperBound)
            pieces.append(NSRange(location: place, length: end - place))
            place = end
        }
        return pieces
    }

    private func lineAddress(_ range: NSRange) -> String {
        let first = Lines.number(at: range.location, in: text)
        // Ending just past a newline is ending on that line, not the next.
        let last = Lines.number(at: range.length > 0 ? range.upperBound - 1 : range.location, in: text)
        return first == last ? "\(first)" : "\(first),\(last)"
    }
}

private extension Reader {
    /// Commands one to a line, up to the end or, nested, the closing brace.
    mutating func commands(nested: Bool) throws -> [SamCommand] {
        var commands: [SamCommand] = []
        while true {
            while let c = peek, c == " " || c == "\t" || c == "\n" { next() }
            if atEnd {
                if nested { throw EditError("no closing }") }
                return commands
            }
            if nested, peek == "}" {
                next()
                return commands
            }
            commands.append(try command())
        }
    }

    mutating func command() throws -> SamCommand {
        skipBlanks()
        let address = try address()
        skipBlanks()
        guard let c = peek, c != "\n", c != "}" else {
            guard address != nil else { throw EditError("no command") }
            return SamCommand(address: address, action: .select)
        }
        next()
        return SamCommand(address: address, action: try action(c))
    }

    private mutating func action(_ c: Unicode.Scalar) throws -> SamCommand.Action {
        switch c {
        case "a": return .append(try text())
        case "i": return .insert(try text())
        case "c": return .change(try text())
        case "d":
            try finish(c)
            return .delete
        case "p":
            try finish(c)
            return .print
        case "u":
            try finish(c)
            return .undo
        case "=":
            let characters = peek == "#"
            if characters { next() }
            try finish(c)
            return .whereAmI(characters: characters)
        case "s":
            let number = self.number() ?? 1
            guard number > 0 else { throw EditError("s counts matches from 1") }
            let delimiter = try self.delimiter()
            let pattern = delimited(by: delimiter), template = delimited(by: delimiter)
            let all = peek == "g"
            if all { next() }
            try finish(c)
            return .substitute(pattern, with: template, number: number, all: all)
        case "m", "t":
            guard let target = try address() else { throw EditError("\(c) needs an address") }
            try finish(c)
            return c == "m" ? .move(target) : .copy(target)
        case "x":
            // With no pattern, a space comes between it and its command.
            if let after = peek, after != " ", after != "\t", after != "\n" {
                let delimiter = try self.delimiter()
                return .each(delimited(by: delimiter), try inner())
            }
            return .each(nil, try inner())
        case "y":
            let delimiter = try self.delimiter()
            return .between(delimited(by: delimiter), try inner())
        case "g", "v":
            let delimiter = try self.delimiter()
            return .when(delimited(by: delimiter), matches: c == "g", try inner())
        case "|", "<", ">":
            let command = line().trimmingCharacters(in: .whitespaces)
            guard !command.isEmpty else { throw EditError("\(c) needs a command") }
            return .shell(c, command)
        case "{":
            return .group(try commands(nested: true))
        default:
            throw EditError("unknown command \(c)")
        }
    }

    /// The command after x and the like; p if there isn't one.
    private mutating func inner() throws -> SamCommand {
        skipBlanks()
        if atEnd || peek == "\n" || peek == "}" { return SamCommand(address: nil, action: .print) }
        return try command()
    }

    private mutating func delimiter() throws -> Unicode.Scalar {
        skipBlanks()
        guard let c = next(), !c.properties.isAlphabetic, !("0"..."9").contains(c), c != "\n", c != "\\" else {
            throw EditError("expected a delimiter such as /")
        }
        return c
    }

    /// Text between delimiters or, if the line ends here, the lines up to one that's just a dot.
    private mutating func text() throws -> String {
        skipBlanks()
        if peek == "\n" {
            next()
            var text = ""
            while !atEnd {
                let line = self.line()
                if line == "." { break }
                text += line + "\n"
            }
            return text
        }
        return Sam.plain(delimited(by: try delimiter()))
    }

    private mutating func finish(_ c: Unicode.Scalar) throws {
        skipBlanks()
        guard let after = peek, after != "\n", after != "}" else { return }
        throw EditError("unexpected \(after) after \(c)")
    }
}

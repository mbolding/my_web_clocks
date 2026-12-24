// Words — commands of your own, kept in a plain text file, as "word = what it does" lines,
// and the small things some built-in ones need: arithmetic, and times for Timer and Alarm.
// They come from mbHome, the Android launcher with Acme's ideas in it.

import Foundation

struct Words {
    /// What one of your words turned out to mean.
    enum Meaning: Equatable {
        case link(URL)
        /// A command to run. One for the shell finds the selected text in $TAGLINE_ARG, since
        /// text put in the line itself could be taken for more commands.
        case command(String, environment: [String: String])
        case problem(String)
    }

    /// The file they're kept in, Tagline's own, which Markdown Editor reads too.
    static let path = Names.home + "/Library/Application Support/Tagline/words"

    /// Tagline's built-in commands, which Markdown Editor mostly doesn't have.
    static let builtIn: Set<String> = [
        "Cut", "Snarf", "Copy", "Paste", "Undo", "Redo", "New", "Newcol", "Del", "Delete", "Delcol", "Sort", "Zerox",
        "Get", "Put", "Putall", "Look", "Edit", "Font", "Tab", "Indent", "ID", "Kill", "Dump", "Load", "Help", "Exit",
        "win", "Local", "Words", "Timer", "Alarm", "Mail", "Share",
    ]

    static let argument = "TAGLINE_ARG"
    /// Holds the selected text's place until it's known what the line is for.
    private static let place = "\u{E000}"

    private var rules: [String: String] = [:]

    /// An empty file means the words Tagline starts with.
    init(_ text: String) {
        let blank = text.allSatisfy(\.isWhitespace)
        for line in (blank ? Words.standard : text).split(whereSeparator: \.isNewline) {
            let line = line.trimmingCharacters(in: .whitespaces)
            guard !line.hasPrefix("#"), let equals = line.firstIndex(of: "=") else { continue }
            let word = line[..<equals].trimmingCharacters(in: .whitespaces)
            let target = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
            if !word.isEmpty, !target.isEmpty, !word.contains(where: \.isWhitespace) { rules[word] = target }
        }
    }

    subscript(word: String) -> String? { rules[word] }

    /// What a line that starts with one of your words means, or nil if it doesn't. `typed`
    /// follows the word; `taken` is selected text, used if the word wants something ($*)
    /// and nothing was typed; `handed` is text given to the command by a chord.
    func meaning(of word: String, typed: String, taken: String? = nil, handed: String? = nil,
                 builtIn: (String) -> Bool) -> Meaning? {
        guard rules[word] != nil else { return nil }
        var word = word, rest = typed, used: Set<String> = []
        var selected = handed
        if selected != nil { rest += (rest.isEmpty ? "" : " ") + Words.place }
        while let target = rules[word], used.insert(word).inserted {
            let wants = target.contains("$*")
            if wants, rest.isEmpty {
                guard let text = taken, !text.allSatisfy(\.isWhitespace) else {
                    return .problem("\(word): needs something after it, or some text selected")
                }
                selected = text
                rest = Words.place
            }
            if Words.isLink(target) {
                let text = rest.replacingOccurrences(of: Words.place, with: Words.oneLine(selected ?? ""))
                let link = target.replacingOccurrences(of: "$*", with: Words.encoded(text))
                guard let url = URL(string: link) else { return .problem("\(word): \(link) isn't a link") }
                return .link(url)
            }
            // Like a shell's alias, one without $* takes what follows on its end.
            let line = wants ? target.replacingOccurrences(of: "$*", with: rest) : target + (rest.isEmpty ? "" : " " + rest)
            let next = line.prefix { !$0.isWhitespace }
            word = String(next)
            rest = line.dropFirst(next.count).trimmingCharacters(in: .whitespaces)
        }
        let line = word + (rest.isEmpty ? "" : " " + rest)
        guard let selected, line.contains(Words.place) else { return .command(line, environment: [:]) }
        // These would read the selected text as a script or a shell line.
        if ["Edit", "win", "Local"].contains(word) {
            return .problem("\(word) can't be given selected text by a word; type it instead")
        }
        if builtIn(word) {
            return .command(line.replacingOccurrences(of: Words.place, with: Words.oneLine(selected)), environment: [:])
        }
        return .command(line.replacingOccurrences(of: Words.place, with: "\"$\(Words.argument)\""),
                        environment: [Words.argument: selected])
    }

    /// The address in one of your words that's a mailto: link.
    func address(of name: String) -> String? {
        if name.contains("@") { return name }
        guard let target = rules[name], target.lowercased().hasPrefix("mailto:") else { return nil }
        return String(target.dropFirst(7).prefix { $0 != "?" })
    }

    private static func isLink(_ target: String) -> Bool {
        !target.contains(where: \.isWhitespace) && target.range(of: "^[A-Za-z][A-Za-z0-9+.-]*:", options: .regularExpression) != nil
    }

    static func encoded(_ text: String) -> String {
        let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return text.addingPercentEncoding(withAllowedCharacters: plain) ?? ""
    }

    static func oneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    static let standard = """
    # Your own commands, one to a line: word = what it does. Put saves them, and they
    # work at once. Save the file empty to get this one back.
    #
    # A link opens. Anything else runs, as a command of Tagline's or in the shell.
    # $* stands for what follows the word or, if nothing does, the selected text.
    # Leave the quotes off it: selected text is handed over as it is, whatever is in it.
    # Your words come before Tagline's own and the shell's.
    #
    # A few to try, without the # in front:
    #   gs = git status -s
    #   fmt = |fmt -w 72
    #   todo = Edit ,x/TODO.*/=
    #   ann = mailto:ann@example.com        then: Mail ann lunch on Friday
    #   box = win ssh me@example.com

    g = https://www.google.com/search?q=$*
    w = https://en.wikipedia.org/wiki/Special:Search?search=$*
    map = https://maps.apple.com/?q=$*
    hn = https://news.ycombinator.com
    tea = Timer 4 tea
    wifi = x-apple.systempreferences:com.apple.wifi-settings-extension

    """
}

// MARK: - Times

enum Times {
    /// A length of time and what follows it: 5, 90s, 1.5h, 2 hours or 4:30 (minutes and
    /// seconds). A plain number is minutes.
    static func length(_ text: String) -> (seconds: Int, label: String)? {
        if let parts = match("^(\\d{1,4}):([0-5]\\d)(?:\\s+(.*))?$", text) {
            return checked(Double(parts[0])! * 60 + Double(parts[1])!, parts[2])
        }
        let units = "s|secs?|seconds?|m|mins?|minutes?|h|hrs?|hours?"
        guard let parts = match("^(\\d{1,6}(?:\\.\\d{1,6})?)\\s*(\(units))?(?:\\s+(.*))?$", text) else { return nil }
        let unit: Double = parts[1].lowercased().hasPrefix("s") ? 1 : parts[1].lowercased().hasPrefix("h") ? 3600 : 60
        return checked(Double(parts[0])! * unit, parts[2])
    }

    private static func checked(_ seconds: Double, _ label: String) -> (seconds: Int, label: String)? {
        let seconds = Int(seconds.rounded())
        return (1...86_400).contains(seconds) ? (seconds, label) : nil
    }

    /// The next time a clock says this, and what follows it: 6:30, 18:45, 7am or 7:15 pm.
    static func clock(_ text: String, after now: Date, calendar: Calendar = .current) -> (date: Date, label: String)? {
        guard let parts = match("^(\\d{1,2})(?::([0-5]\\d))?\\s*(am|pm|a|p)?(?:\\s+(.*))?$", text), var hour = Int(parts[0]) else { return nil }
        let half = parts[2].lowercased()
        if !half.isEmpty {
            guard (1...12).contains(hour) else { return nil }
            hour = hour % 12 + (half.hasPrefix("p") ? 12 : 0)
        }
        guard hour < 24, let date = calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: Int(parts[1]) ?? 0, second: 0),
                                                       matchingPolicy: .nextTime) else { return nil }
        return (date, parts[3])
    }

    static func written(_ seconds: Int) -> String {
        func count(_ number: Int, _ unit: String) -> String { "\(number) \(unit)\(number == 1 ? "" : "s")" }
        if seconds < 60 { return count(seconds, "second") }
        if seconds % 3600 == 0 { return count(seconds / 3600, "hour") }
        if seconds % 60 == 0 { return count(seconds / 60, "minute") }
        if seconds > 3600 { return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60) }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// The parts a pattern found, empty where one wasn't there.
    private static func match(_ pattern: String, _ text: String) -> [String]? {
        let whole = text as NSString
        guard let found = try! NSRegularExpression(pattern: pattern, options: .caseInsensitive)
            .firstMatch(in: text, range: NSRange(location: 0, length: whole.length)) else { return nil }
        return (1..<found.numberOfRanges).map { found.range(at: $0).location == NSNotFound ? "" : whole.substring(with: found.range(at: $0)) }
    }
}

// MARK: - Arithmetic

/// Sums such as 2+2*3, (1+2)^10, sqrt(2) and 17%5.
struct Sum {
    private let text: [Character]
    private var index = 0
    private struct Wrong: Error {}

    /// The answer, or nil if it isn't a sum. A number by itself isn't, nor is a date or a
    /// phone number.
    static func answer(_ line: String) -> String? {
        let line = line.trimmingCharacters(in: .whitespaces)
        guard line.count <= 200, line.contains(where: { "+-*/^%(".contains($0) }), Double(line) == nil,
              line.range(of: "^[0-9]+-[0-9]+-[0-9]+$", options: .regularExpression) == nil else { return nil }
        var sum = Sum(text: Array(line))
        guard let value = try? sum.expression(), sum.next == nil, !value.isNaN else { return nil }
        if value.isInfinite { return value > 0 ? "∞" : "-∞" }
        if value == value.rounded(), abs(value) < 1e15 { return String(Int(value)) }
        return String(format: "%.10g", value)
    }

    private init(text: [Character]) { self.text = text }

    private var next: Character? {
        mutating get {
            while index < text.count, text[index] == " " { index += 1 }
            return index < text.count ? text[index] : nil
        }
    }

    private mutating func take(_ wanted: Character) -> Bool {
        guard next == wanted else { return false }
        index += 1
        return true
    }

    private mutating func expression() throws -> Double {
        var value = try product()
        while true {
            if take("+") { value += try product() } else if take("-") { value -= try product() } else { return value }
        }
    }

    private mutating func product() throws -> Double {
        var value = try signed()
        while true {
            if take("*") { value *= try signed() } else if take("/") { value /= try signed() }
            else if take("%") { value = value.truncatingRemainder(dividingBy: try signed()) } else { return value }
        }
    }

    private mutating func signed() throws -> Double {
        if take("-") { return -(try signed()) }
        if take("+") { return try signed() }
        let base = try atom()
        return take("^") ? pow(base, try signed()) : base
    }

    private mutating func atom() throws -> Double {
        if take("(") {
            let value = try expression()
            guard take(")") else { throw Wrong() }
            return value
        }
        guard let first = next else { throw Wrong() }
        let start = index
        if first.isASCII, first.isNumber || first == "." {
            while index < text.count, text[index].isASCII, text[index].isNumber || text[index] == "." { index += 1 }
            guard let value = Double(String(text[start..<index])) else { throw Wrong() }
            return value
        }
        while index < text.count, text[index].isASCII, text[index].isLetter { index += 1 }
        switch String(text[start..<index]) {
        case "pi": return .pi
        case "e": return M_E
        case "sqrt": return try atom().squareRoot()
        case "sin": return sin(try atom())
        case "cos": return cos(try atom())
        case "tan": return tan(try atom())
        case "ln": return log(try atom())
        case "log": return log10(try atom())
        case "abs": return abs(try atom())
        default: throw Wrong()
        }
    }
}

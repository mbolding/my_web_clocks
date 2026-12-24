// Syntax — where the Markdown is in a text: the fenced code blocks and the patterns for the
// rest. Needs only Foundation, so it can be tested without a Mac.

import Foundation

/// The fenced code blocks (``` or ~~~) in the text. A block runs from its opening fence to
/// a closing one of the same character and at least the same length, or to the end.
struct Fences {
    struct Block {
        var range: NSRange
        var fences: [NSRange]
    }

    var blocks: [Block] = []
    /// Each opening and closing fence's character and length, which is all that decides
    /// which lines are code; it doesn't change when text elsewhere moves the fences along.
    var shape: [Int] = []

    init(_ string: String) {
        let ns = string as NSString
        var open: (range: NSRange, char: unichar, length: Int)?
        for m in Rules.fence.matches(in: string, range: NSRange(location: 0, length: ns.length)) {
            let line = ns.lineRange(for: m.range)
            let marker = m.range(at: 1)
            let char = ns.character(at: marker.location)
            let info = ns.substring(with: m.range(at: 2))
            if let o = open {
                guard char == o.char, marker.length >= o.length,
                      info.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
                blocks.append(Block(range: NSUnionRange(o.range, line), fences: [o.range, line]))
                shape.append(-marker.length)
                open = nil
            } else {
                // ```code``` on one line is a code span, not a fence.
                if char == 0x60, info.contains("`") { continue }
                open = (line, char, marker.length)
                shape.append(Int(char) << 16 | marker.length)
            }
        }
        if let o = open {
            blocks.append(Block(range: NSRange(location: o.range.location, length: ns.length - o.range.location), fences: [o.range]))
        }
    }
}

/// The patterns, compiled once. Each runs over a stretch of whole lines.
enum Rules {
    private static func make(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: .anchorsMatchLines)
    }

    static let fence = make("^ {0,3}(`{3,}|~{3,})([^\\n]*)$")
    static let heading = make("^ {0,3}(#{1,6})(?=[ \\t]|$)[^\\n]*")
    static let rule = make("^ {0,3}([-*_])(?:[ \\t]*\\1){2,}[ \\t]*$|^ {0,3}=+[ \\t]*$")
    static let quote = make("^ {0,3}(?:>[ \\t]?)+")
    // A bullet or number after any quote markers, and a task box after it.
    static let list = make("^(?:[ \\t]*>)*[ \\t]*([-*+]|\\d{1,9}[.)])[ \\t]+(\\[[ xX]\\](?=[ \\t]))?")
    // A run of backticks, then anything up to a run of exactly the same length.
    static let code = make("(?<!`)(`+)(?=[^`\\n])[^\\n]*?(?<=[^`])\\1(?!`)")
    static let link = make("!?\\[([^\\]\\n]*)\\]\\(([^)\\n]*)\\)")
    static let autolink = make("<((?:https?|mailto):[^>\\s]+)>")
    static let strongEmphasis = make("(?<![\\\\*])\\*\\*\\*(?=[^\\s*])[^\\n]*?(?<=[^\\s*\\\\])\\*\\*\\*(?!\\*)")
    static let strongStar = make("(?<!\\\\)\\*\\*(?=[^\\s*])[^\\n]*?(?<=[^\\s\\\\])\\*\\*")
    static let strongUnderscore = make("(?<![\\\\\\w])__(?=[^\\s_])[^\\n]*?(?<=[^\\s\\\\])__(?!\\w)")
    static let emphasisStar = make("(?<![\\\\*])\\*(?=[^\\s*])[^\\n]*?(?<=[^\\s*\\\\])\\*(?!\\*)")
    static let emphasisUnderscore = make("(?<![\\\\\\w])_(?=[^\\s_])[^\\n]*?(?<=[^\\s_\\\\])_(?!\\w)")
    static let strike = make("(?<!~)~~(?=\\S)[^\\n]*?(?<=\\S)~~(?!~)")
}

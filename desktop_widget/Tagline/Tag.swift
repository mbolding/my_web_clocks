// Tag — the line of text above a window. Left of the bar come the window's name and the
// commands that suit its state, which are kept up to date; right of it is yours to write in.
// A name may have spaces in it: it runs up to the first of the commands.

import Foundation

enum Tag {
    private static let firstCommand = " Del Snarf"

    /// Where the name is.
    static func nameRange(in tag: NSString) -> NSRange {
        let left = NSRange(location: 0, length: bar(in: tag) ?? tag.length)
        let commands = tag.range(of: firstCommand, options: .literal, range: left)
        if commands.location != NSNotFound { return NSRange(location: 0, length: commands.location) }
        // Someone has edited the commands away, so the name is the first word.
        let blank = tag.rangeOfCharacter(from: .whitespacesAndNewlines, range: left)
        return blank.location == NSNotFound ? left : NSRange(location: 0, length: blank.location)
    }

    static func name(in tag: String) -> String {
        let tag = tag as NSString
        return tag.substring(with: nameRange(in: tag)).trimmingCharacters(in: .whitespaces)
    }

    /// The bar that ends the part kept up to date.
    static func bar(in tag: NSString) -> Int? {
        let commands = tag.range(of: firstCommand, options: .literal)
        let from = commands.location == NSNotFound ? 0 : commands.location
        let bar = tag.range(of: " |", options: .literal, range: NSRange(location: from, length: tag.length - from))
        return bar.location == NSNotFound ? nil : bar.location + 1
    }

    /// What goes between the name and the bar.
    static func commands(canUndo: Bool, canRedo: Bool, dirty: Bool, folder: Bool) -> String {
        var commands = firstCommand
        if canUndo { commands += " Undo" }
        if canRedo { commands += " Redo" }
        if folder { commands += " Get" }
        if dirty { commands += " Put" }
        return commands + " "
    }

    /// The change that brings the commands up to date, or nil if they already are.
    static func repair(_ tag: String, commands: String) -> TextChange? {
        let tag = tag as NSString
        let name = nameRange(in: tag)
        guard let bar = bar(in: tag) else {
            // Everything past the name was lost with the bar.
            return TextChange(range: NSRange(location: name.upperBound, length: tag.length - name.upperBound),
                              text: commands + "| Look ")
        }
        let range = NSRange(location: name.upperBound, length: bar - name.upperBound)
        return tag.substring(with: range) == commands ? nil : TextChange(range: range, text: commands)
    }
}

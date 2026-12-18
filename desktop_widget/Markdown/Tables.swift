// Tables — GitHub-style pipe tables in the editor. The text stays as it is in the file;
// the pipes and the rule under the header are dimmed, the header is bold, and the columns
// line up because the space before each pipe is widened (kerned) to the widest cell in its
// column, in whatever font the cells are drawn in. Saving writes exactly what was typed.

import AppKit

/// A pipe table: a header row, the rule under it (`| --- | :---: | ---: |`), which sets
/// each column's alignment, and the rows after it, up to the first line without a pipe.
struct PipeTable {
    enum Align { case left, center, right }

    struct Cell {
        /// Everything between the pipes, spaces included.
        var range: NSRange
        /// The pipe before it, unless it's the first cell of a row with no leading pipe.
        var opening: Int?
        /// The pipe after it, unless it's the last cell of a row with no trailing pipe.
        var closing: Int?
    }

    struct Row {
        var line: NSRange
        var pipes: [Int]
        var cells: [Cell]
    }

    var header: Row
    var rule: Row
    var rows: [Row]
    var aligns: [Align]

    var lines: [Row] { [header, rule] + rows }

    /// The tables among the lines of `range`, which must be whole lines.
    static func find(in ns: NSString, range: NSRange) -> [PipeTable] {
        var lines: [NSRange] = []
        var location = range.location
        while location < NSMaxRange(range) {
            var start = 0, end = 0, contentsEnd = 0
            ns.getLineStart(&start, end: &end, contentsEnd: &contentsEnd, for: NSRange(location: location, length: 0))
            lines.append(NSRange(location: start, length: contentsEnd - start))
            location = end
        }

        var tables: [PipeTable] = []
        var i = 0
        while i + 1 < lines.count {
            guard let header = row(ns, lines[i]), let rule = row(ns, lines[i + 1]),
                  let aligns = aligns(ns, rule), aligns.count == header.cells.count else {
                i += 1
                continue
            }
            var table = PipeTable(header: header, rule: rule, rows: [], aligns: aligns)
            i += 2
            while i < lines.count, let body = row(ns, lines[i]) {
                table.rows.append(body)
                i += 1
            }
            tables.append(table)
        }
        return tables
    }

    /// A line cut into cells at its pipes (a `\|` is part of the text), or nil if it has none.
    static func row(_ ns: NSString, _ line: NSRange) -> Row? {
        var pipes: [Int] = []
        for i in line.location..<NSMaxRange(line) where ns.character(at: i) == 0x7C {
            if i > line.location, ns.character(at: i - 1) == 0x5C { continue }
            pipes.append(i)
        }
        guard !pipes.isEmpty else { return nil }

        // Whitespace outside a leading or trailing pipe isn't part of any cell.
        var start = line.location, end = NSMaxRange(line)
        while start < end, isSpace(ns.character(at: start)) { start += 1 }
        while end > start, isSpace(ns.character(at: end - 1)) { end -= 1 }
        let leading = pipes.first == start
        let trailing = pipes.last == end - 1 && !(leading && pipes.count == 1)

        var cells: [Cell] = []
        var opening: Int? = leading ? pipes[0] : nil
        var from = leading ? pipes[0] + 1 : start
        for pipe in pipes.dropFirst(leading ? 1 : 0) {
            cells.append(Cell(range: NSRange(location: from, length: pipe - from), opening: opening, closing: pipe))
            opening = pipe
            from = pipe + 1
        }
        if !trailing {
            cells.append(Cell(range: NSRange(location: from, length: end - from), opening: opening, closing: nil))
        }
        return Row(line: line, pipes: pipes, cells: cells)
    }

    /// The alignments a rule row sets, or nil if the row isn't a rule.
    static func aligns(_ ns: NSString, _ row: Row) -> [Align]? {
        var aligns: [Align] = []
        for cell in row.cells {
            let text = ns.substring(with: cell.range).trimmingCharacters(in: .whitespaces)
            guard text.range(of: "^:?-+:?$", options: .regularExpression) != nil else { return nil }
            let left = text.hasPrefix(":"), right = text.hasSuffix(":")
            aligns.append(left && right ? .center : right ? .right : .left)
        }
        return aligns.isEmpty ? nil : aligns
    }

    private static func isSpace(_ c: unichar) -> Bool { c == 0x20 || c == 0x09 }

    /// The stretch of text to redo after an edit in `range`: it, and the lines with a pipe
    /// on either side of it, since a change to one line of a table can change how every
    /// other line of it lines up, or whether they're a table at all.
    static func run(around range: NSRange, in ns: NSString) -> NSRange {
        var start = range.location, end = NSMaxRange(range)
        while start > 0 {
            let line = ns.lineRange(for: NSRange(location: start - 1, length: 0))
            guard ns.range(of: "|", range: line).location != NSNotFound else { break }
            start = line.location
        }
        while end < ns.length {
            let line = ns.lineRange(for: NSRange(location: end, length: 0))
            guard ns.range(of: "|", range: line).location != NSNotFound else { break }
            end = NSMaxRange(line)
        }
        return NSRange(location: start, length: end - start)
    }
}

extension MarkdownHighlighter {
    /// Colours and lines up the tables in `range`. Runs after the inline spans, so a cell
    /// with `code` or **bold** in it is measured in the font it's drawn in.
    func highlightTables(_ storage: NSTextStorage, in range: NSRange) {
        let ns = storage.string as NSString
        for table in PipeTable.find(in: ns, range: range) {
            for line in table.lines {
                for pipe in line.pipes {
                    storage.addAttribute(.foregroundColor, value: MarkdownTheme.markup, range: NSRange(location: pipe, length: 1))
                }
            }
            storage.addAttribute(.foregroundColor, value: MarkdownTheme.markup, range: table.rule.line)
            for i in table.rule.line.location..<NSMaxRange(table.rule.line) where ns.character(at: i) == 0x3A {
                storage.addAttribute(.foregroundColor, value: theme.accent, range: NSRange(location: i, length: 1))
            }
            for cell in table.header.cells where cell.range.length > 0 {
                storage.enumerateAttribute(.font, in: cell.range) { value, run, _ in
                    guard let font = value as? NSFont else { return }
                    storage.addAttribute(.font, value: NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask), range: run)
                }
            }
            align(table, in: storage)
        }
    }

    private func align(_ table: PipeTable, in storage: NSTextStorage) {
        let ns = storage.string as NSString
        let columns = table.aligns.count
        let lines = table.lines
        let widths = lines.map { line in
            line.cells.prefix(columns).map { $0.range.length == 0 ? 0 : storage.attributedSubstring(from: $0.range).size().width }
        }
        var column = [CGFloat](repeating: 0, count: columns)
        for row in widths { for (c, w) in row.enumerated() { column[c] = max(column[c], w) } }

        func widen(after index: Int, by amount: CGFloat) {
            let glyph = ns.rangeOfComposedCharacterSequence(at: index)
            let old = (storage.attribute(.kern, at: glyph.location, effectiveRange: nil) as? NSNumber)?.doubleValue ?? 0
            storage.addAttribute(.kern, value: old + Double(amount), range: glyph)
        }

        for (n, line) in lines.enumerated() {
            for (c, cell) in line.cells.prefix(columns).enumerated() {
                let pad = column[c] - widths[n][c]
                // A last cell with no pipe after it has nothing to line up.
                guard pad > 0.5, let closing = cell.closing else { continue }
                // The rule is left as dashes running from the left, whatever it says.
                let align = n == 1 ? .left : table.aligns[c]
                switch (align, cell.opening) {
                case (.right, let opening?):
                    widen(after: opening, by: pad)
                case (.center, let opening?):
                    widen(after: opening, by: pad / 2)
                    widen(after: closing - 1, by: pad / 2)
                default:
                    widen(after: closing - 1, by: pad)
                }
            }
        }
    }
}

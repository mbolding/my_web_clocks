// Desk — everything in the app's window: the top tag, and the columns side by side below it.

import AppKit

final class Desk: NSView {
    static let startingTag = "Newcol win Kill Putall Dump Words Help Exit "
    /// What it was before there was a win, for sessions from then.
    static let formerTags = ["Newcol Kill Putall Dump Help Exit", "Newcol win Kill Putall Dump Help Exit"]

    private(set) var tagView: TagView!
    private(set) var columns: [ColumnView] = []
    var strip = Strip()
    /// Where the keyboard last was, which commands in the tags of columns and the desk act on.
    private(set) weak var lastPane: PaneView?
    private(set) weak var lastColumn: ColumnView?
    /// What was last selected anywhere, to hand to a command.
    private(set) var lastSelection: String?
    /// Commands still running, whose names lead the top tag.
    private(set) var running: [ShellCommand] = []
    private var runningNames = ""
    private let noteView = NoteView.make()
    private var notes = 0

    override var isFlipped: Bool { true }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 1100, height: 720))
        tagView = TagView(desk: self, box: nil)
        tagView.set(Desk.startingTag)
        tagView.onEdit = { [weak self] in self?.arrange() }
        noteView.font = Look.font(fixed: false)
        tagView.note = noteView
        addSubview(tagView)
    }

    required init?(coder: NSCoder) { fatalError() }

    var panes: [PaneView] { columns.flatMap(\.panes) }
    /// Every text there is, each once.
    var buffers: [Buffer] {
        var seen = Set<ObjectIdentifier>()
        return panes.map(\.buffer).filter { seen.insert(ObjectIdentifier($0)).inserted }
    }

    // MARK: - Layout

    func arrange() {
        guard bounds.width > 0 else { return }
        let height = tagView.height(at: bounds.width)
        tagView.frame = NSRect(x: 0, y: 0, width: bounds.width, height: height)
        tagView.arrange()
        strip.fit(Double(bounds.width), least: columns.map { _ in Double(ColumnView.leastWidth) })
        let top = height + Look.lineWidth
        for (index, column) in columns.enumerated() {
            let left = CGFloat(strip.start(of: index)).rounded()
            let right = CGFloat(strip.start(of: index) + strip.sizes[index]).rounded()
            // A line between it and the next one.
            let gap = index == columns.count - 1 ? 0 : Look.lineWidth
            column.frame = NSRect(x: left, y: top, width: right - left - gap, height: max(0, bounds.height - top))
        }
        needsDisplay = true
    }

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        if tagView != nil { arrange() }
    }

    override func draw(_ dirtyRect: NSRect) {
        Look.line.setFill()
        bounds.fill()
        if columns.isEmpty {
            NSColor.white.setFill()
            NSRect(x: 0, y: tagView.frame.maxY + Look.lineWidth, width: bounds.width, height: bounds.height).fill()
        }
    }

    // MARK: - Columns

    @discardableResult
    func addColumn(after neighbour: ColumnView? = nil) -> ColumnView {
        let column = ColumnView(desk: self)
        var index = columns.count - 1
        if let neighbour, let found = columns.firstIndex(where: { $0 === neighbour }) { index = found }
        let middle = columns.isEmpty ? 0 : strip.start(of: index) + strip.sizes[index] * 0.5
        insert(column, at: middle)
        return column
    }

    private func insert(_ column: ColumnView, at position: Double) {
        let index = strip.insert(at: position, least: Double(ColumnView.leastWidth), total: Double(bounds.width))
        columns.insert(column, at: index)
        addSubview(column)
        lastColumn = column
        arrange()
    }

    /// Puts a column back with a width of its own, when restoring them.
    func restore(_ column: ColumnView, size: Double) {
        columns.append(column)
        strip = Strip(strip.sizes + [size])
        addSubview(column)
    }

    func remove(_ column: ColumnView) {
        guard let index = columns.firstIndex(where: { $0 === column }) else { return }
        for pane in column.panes { discard(pane) }
        columns.remove(at: index)
        strip.remove(index)
        column.removeFromSuperview()
        // It may not be gone yet, and a new window shouldn't go into it.
        if lastColumn === column { lastColumn = nil }
        arrange()
    }

    func removeAll() {
        for column in columns { remove(column) }
    }

    /// A column's box let go somewhere: its left edge goes there, if that's not off to the
    /// left of the first one.
    func drop(_ column: ColumnView, at point: NSPoint) {
        let x = Double(convert(point, from: nil).x)
        guard let index = columns.firstIndex(where: { $0 === column }), columns.count > 1 else { return }
        if index == 0, x < strip.sizes[0] { return }
        columns.remove(at: index)
        strip.remove(index)
        insert(column, at: max(0, x))
    }

    /// A window's box let go: the window's top goes there, in whichever column it's over.
    func drop(_ pane: PaneView, at point: NSPoint) {
        let place = convert(point, from: nil)
        guard let index = strip.piece(at: Double(place.x)) else { return }
        columns[index].drop(pane, at: columns[index].convert(point, from: nil).y)
    }

    // MARK: - Windows

    /// Adds a window to a column: the one given, or the last one used, or a new one if
    /// there are none.
    @discardableResult
    func add(_ buffer: Buffer, in column: ColumnView? = nil) -> PaneView {
        let pane = PaneView(buffer: buffer, desk: self)
        (column ?? lastColumn ?? columns.last ?? addColumn()).add(pane)
        buffer.refresh()
        return pane
    }

    /// Takes a window away without asking.
    func discard(_ pane: PaneView) {
        pane.column?.remove(pane)
        pane.buffer.remove(pane)
        if lastPane === pane { lastPane = nil }
    }

    func pane(for path: String) -> PaneView? {
        func bare(_ path: String) -> String { path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path }
        let wanted = bare(path)
        // The one last used, if there are several copies.
        let named = panes.filter { !$0.buffer.name.isEmpty }
        var found = named.filter { bare($0.buffer.path) == wanted }
        if found.isEmpty {
            // The same file may go by another name, through a link: /tmp is /private/tmp.
            let real = FileText.real(wanted)
            found = named.filter { FileText.real(bare($0.buffer.path)) == real }
        }
        return found.first { $0 === lastPane } ?? found.first
    }

    /// The window's own text, or a column's or the desk's last one, for a command to act on.
    func subject(of view: PaneText?) -> PaneView? {
        if let pane = view?.pane { return pane }
        if let column = view?.column, let last = lastPane, last.column !== column { return column.panes.first }
        return lastPane
    }

    func activated(_ view: PaneText) {
        if let pane = view.pane { lastPane = pane }
        if let column = view.pane?.column ?? view.column { lastColumn = column }
    }

    func selectionChanged(in view: PaneText) {
        let range = view.selectedRange()
        if range.length > 0, range.length < 100_000 { lastSelection = view.selectedText }
    }

    // MARK: - Messages

    /// Adds to the +Errors window of a folder, opening it if need be.
    func report(_ message: String, in folder: String = Names.home + "/") {
        guard !message.isEmpty else { return }
        let path = folder + "+Errors"
        let pane: PaneView
        if let there = self.pane(for: path) {
            pane = there
        } else {
            pane = add(Buffer(name: Names.shown(path)), in: columns.last)
        }
        let end = pane.buffer.storage.length
        pane.buffer.append(message)
        pane.column?.show(pane)
        // Show the end, unless you've clicked back up in it to read something.
        if pane.body.selectedRange().location >= end || window?.firstResponder !== pane.body {
            pane.body.setSelectedRange(NSRange(location: pane.buffer.storage.length, length: 0))
            pane.body.scrollRangeToVisible(pane.body.selectedRange())
        }
    }

    /// Shows a few words at the right of the top tag, until the next ones or for a while.
    func note(_ words: String) {
        notes += 1
        let this = notes
        noteView.stringValue = words
        noteView.isHidden = words.isEmpty
        arrange()
        guard !words.isEmpty else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + NoteView.lasts) { [weak self] in
            if let self, notes == this { note("") }
        }
    }

    // MARK: - Running commands

    func started(_ command: ShellCommand) {
        running.append(command)
        showRunning()
    }

    func finished(_ command: ShellCommand) {
        running.removeAll { $0 === command }
        showRunning()
    }

    private func showRunning() {
        let names = running.map { $0.name + " " }.joined()
        let tag = tagView.string as NSString
        let old = tag.hasPrefix(runningNames) ? (runningNames as NSString).length : 0
        tagView.change(NSRange(location: 0, length: old), to: names)
        runningNames = names
        arrange()
    }

    func restyle() {
        tagView.restyle()
        for column in columns { column.tagView.restyle() }
        for pane in panes { pane.tagView.restyle() }
        for buffer in buffers { buffer.restyle() }
        for pane in panes where pane.buffer.isFolder { pane.list() }
        arrange()
        for column in columns { column.arrange() }
    }
}

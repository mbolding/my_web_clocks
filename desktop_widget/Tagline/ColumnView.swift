// ColumnView — a column of windows, one above the other, under a tag of its own.

import AppKit

final class ColumnView: NSView {
    static let leastWidth: CGFloat = 90
    static let startingTag = "New Cut Paste Snarf Sort Zerox Delcol "

    unowned let desk: Desk
    let tagView: TagView
    private(set) var panes: [PaneView] = []
    var strip = Strip()
    /// The window that has the whole column for now, hiding the rest.
    private(set) var solo: PaneView?
    private var arranging = false

    override var isFlipped: Bool { true }

    init(desk: Desk, tag: String = ColumnView.startingTag) {
        self.desk = desk
        let box = BoxView()
        tagView = TagView(desk: desk, box: box)
        super.init(frame: .zero)
        tagView.text.column = self
        tagView.set(tag)
        tagView.onEdit = { [weak self] in self?.arrange() }
        box.onDrag = { [weak self] point in self.map { $0.desk.drop($0, at: point) } }
        addSubview(tagView)
    }

    required init?(coder: NSCoder) { fatalError() }

    private var top: CGFloat { tagView.height(at: bounds.width) + Look.lineWidth }
    private var room: Double { max(0, Double(bounds.height - top)) }
    private var least: [Double] { panes.map { Double($0.leastHeight(at: bounds.width)) } }

    func arrange() {
        // Listing a folder again to suit its new width comes back round to here.
        guard !arranging, bounds.width > 0 else { return }
        arranging = true
        defer { arranging = false }
        let top = top
        tagView.frame = NSRect(x: 0, y: 0, width: bounds.width, height: top - Look.lineWidth)
        tagView.arrange()
        strip.fit(room, least: least)
        for (index, pane) in panes.enumerated() {
            pane.isHidden = solo != nil && solo !== pane
            pane.frame = solo === pane
                ? NSRect(x: 0, y: top, width: bounds.width, height: CGFloat(room))
                : NSRect(x: 0, y: top + CGFloat(strip.start(of: index)).rounded(), width: bounds.width,
                         height: (CGFloat(strip.start(of: index) + strip.sizes[index])).rounded() - CGFloat(strip.start(of: index)).rounded())
            pane.arrange()
        }
        needsDisplay = true
    }

    override func setFrameSize(_ size: NSSize) {
        let changed = size != frame.size
        super.setFrameSize(size)
        if changed { arrange() }
    }

    override func draw(_ dirtyRect: NSRect) {
        Look.line.setFill()
        bounds.fill()
        // Bare desk, where there are no windows.
        if panes.isEmpty {
            NSColor.white.setFill()
            NSRect(x: 0, y: top, width: bounds.width, height: bounds.height).fill()
        }
    }

    // MARK: - Windows

    /// Adds a window where there's most room: in the blank part of one that isn't full, or
    /// else the bottom half of the biggest.
    func add(_ pane: PaneView) {
        solo = nil
        var position = 0.0
        if !panes.isEmpty {
            arrange()
            let blanks = panes.map { max(0, Double($0.scroll.frame.height - $0.usedHeight)) }
            let blankest = blanks.indices.max { blanks[$0] < blanks[$1] }!
            let biggest = strip.sizes.indices.max { strip.sizes[$0] < strip.sizes[$1] }!
            position = blanks[blankest] > max(120, room / 4)
                ? strip.start(of: blankest) + strip.sizes[blankest] - blanks[blankest] + 20
                : strip.start(of: biggest) + strip.sizes[biggest] / 2
        }
        insert(pane, at: position)
    }

    func insert(_ pane: PaneView, at position: Double) {
        solo = nil
        pane.column = self
        pane.tagView.text.column = self
        pane.body.column = self
        // The tag's height depends on the width, which it doesn't have yet.
        let index = strip.insert(at: position, least: Double(pane.leastHeight(at: max(bounds.width, Self.leastWidth))), total: room)
        panes.insert(pane, at: index)
        addSubview(pane)
        arrange()
    }

    /// Puts a window back with a size of its own, when restoring them.
    func restore(_ pane: PaneView, size: Double) {
        pane.column = self
        pane.tagView.text.column = self
        pane.body.column = self
        panes.append(pane)
        strip = Strip(strip.sizes + [size])
        addSubview(pane)
    }

    func remove(_ pane: PaneView) {
        guard let index = panes.firstIndex(where: { $0 === pane }) else { return }
        solo = nil
        panes.remove(at: index)
        strip.remove(index)
        pane.removeFromSuperview()
        pane.column = nil
        arrange()
    }

    /// Drops a window at a height in the column, in this column's coordinates.
    func drop(_ pane: PaneView, at y: CGFloat) {
        let position = Double(y - top)
        if pane.column === self, let index = panes.firstIndex(where: { $0 === pane }) {
            // The first window has nothing above it to give its room to.
            if index == 0, panes.count == 1 || position < strip.sizes[0] { return }
        }
        let old = pane.column
        old?.remove(pane)
        insert(pane, at: max(0, position))
    }

    /// A click in a window's box: a bit bigger, as big as it can be with every tag still
    /// showing, or the whole column until the next click.
    func enlarge(_ pane: PaneView, _ button: MouseButton) {
        guard let index = panes.firstIndex(where: { $0 === pane }) else { return }
        let was = solo
        solo = nil
        switch button {
        case .left: if was == nil { strip.grow(index, by: 100, least: least) }
        case .middle: strip.grow(index, by: .infinity, least: least)
        case .right: if was == nil { solo = pane }
        }
        arrange()
    }

    /// Makes sure a window can be seen, with a few lines of its text.
    func show(_ pane: PaneView) {
        guard let index = panes.firstIndex(where: { $0 === pane }) else { return }
        if solo != nil, solo !== pane { solo = nil }
        let wanted = Double(Look.fontSizeLines(4)), body = strip.sizes[index] - least[index]
        if solo == nil, body < wanted { strip.grow(index, by: max(wanted - body, room / 4), least: least) }
        arrange()
    }

    func sort() {
        let order = panes.indices.sorted { panes[$0].buffer.name.localizedStandardCompare(panes[$1].buffer.name) == .orderedAscending }
        strip = Strip(order.map { strip.sizes[$0] })
        panes = order.map { panes[$0] }
        arrange()
    }
}

extension Look {
    /// The height of some lines of text.
    static func fontSizeLines(_ count: Int) -> CGFloat { Settings.fontSize * 1.3 * CGFloat(count) }
}

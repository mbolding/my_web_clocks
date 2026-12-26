// PaneView — a window on the desk: its box and tag, and below them the scroll bar and body.

import AppKit

/// A tag's text with the box beside it, for windows, columns and the desk itself.
final class TagView: NSView {
    let storage = NSTextStorage()
    let text: PaneText
    let box: BoxView?
    private let undo = UndoManager()
    /// Only the desk's has one.
    var note: NoteView? { didSet { if let note { addSubview(note) } } }
    var onEdit: (() -> Void)?

    override var isFlipped: Bool { true }

    init(desk: Desk, box: BoxView?) {
        self.box = box
        text = PaneText.make(storage: storage, isTag: true, desk: desk)
        super.init(frame: .zero)
        text.delegate = self
        addSubview(text)
        if let box { addSubview(box) }
        restyle()
    }

    required init?(coder: NSCoder) { fatalError() }

    var string: String { storage.string }

    /// Changes the tag from the program's side, keeping the cursor where it was in the text.
    func change(_ range: NSRange, to new: String) {
        var selection = text.selectedRange()
        let growth = (new as NSString).length - range.length
        if selection.location >= range.upperBound { selection.location += growth }
        storage.replaceCharacters(in: range, with: NSAttributedString(string: new, attributes: text.typingAttributes))
        undo.removeAllActions()
        text.setSelectedRange(NSRange(location: min(selection.location, storage.length),
                                      length: min(selection.length, storage.length - min(selection.location, storage.length))))
    }

    func set(_ new: String) { change(NSRange(location: 0, length: storage.length), to: new) }

    func restyle() {
        let attributes = Look.attributes(fixed: false, tab: 4)
        storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
        text.typingAttributes = attributes
        note?.font = Look.font(fixed: false)
    }

    /// The text's width, which a note takes some of.
    private func textWidth(in width: CGFloat) -> CGFloat {
        max(20, width - Look.barWidth - (note?.room(in: width) ?? 0))
    }

    /// How tall it is at a width; a long tag wraps rather than hiding its end.
    func height(at width: CGFloat) -> CGFloat {
        let inner = textWidth(in: width)
        if text.frame.width != inner { text.setFrameSize(NSSize(width: inner, height: text.frame.height)) }
        guard let layout = text.layoutManager, let container = text.textContainer else { return 20 }
        layout.ensureLayout(for: container)
        let used = max(layout.usedRect(for: container).height, layout.defaultLineHeight(for: Look.font(fixed: false)))
        return ceil(used) + text.textContainerInset.height * 2
    }

    func arrange() {
        text.frame = NSRect(x: Look.barWidth, y: 0, width: textWidth(in: bounds.width), height: bounds.height)
        if let note {
            let height = ceil(note.intrinsicContentSize.height)
            note.frame = NSRect(x: text.frame.maxX, y: 2, width: max(0, bounds.width - text.frame.maxX - 6), height: height)
        }
        box?.frame = NSRect(x: 0, y: 0, width: Look.barWidth, height: bounds.height)
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        Look.tag.setFill()
        bounds.fill()
    }
}

extension TagView: NSTextViewDelegate {
    func undoManager(for view: NSTextView) -> UndoManager? { undo }
    func textDidChange(_ notification: Notification) { onEdit?() }
}

/// The box at the left of a tag. Dragging it moves the window or column; clicking a
/// window's makes the window bigger. It's filled in while the file has changes to save.
final class BoxView: NSView {
    var filled = false { didSet { if filled != oldValue { needsDisplay = true } } }
    var onClick: ((MouseButton) -> Void)?
    /// Given where it was let go, in the window's coordinates.
    var onDrag: ((NSPoint) -> Void)?

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        Look.box.setFill()
        bounds.fill()
        let inside = bounds.insetBy(dx: 2, dy: 2)
        (filled ? Look.dirty : Look.tag).setFill()
        inside.fill()
    }

    override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { track(event) }
    override func rightMouseDown(with event: NSEvent) { track(event) }
    override func otherMouseDown(with event: NSEvent) { track(event) }

    private func track(_ down: NSEvent) {
        let ends: NSEvent.EventTypeMask = [.leftMouseUp, .rightMouseUp, .otherMouseUp]
        NSCursor.closedHand.push()
        defer { NSCursor.pop() }
        guard let up = window?.nextEvent(matching: ends) else { return }
        let from = down.locationInWindow, to = up.locationInWindow
        if hypot(from.x - to.x, from.y - to.y) < 5 { onClick?(MouseButton(down)) } else { onDrag?(to) }
    }
}

/// Acme's scroll bar. The left button goes back and the right one on, further the lower
/// down the bar you press; the middle one goes straight to that part of the text.
final class ScrollBar: NSView {
    weak var scroll: NSScrollView?

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        Look.bar.setFill()
        bounds.fill()
        guard let scroll, let document = scroll.documentView, document.frame.height > 0 else { return }
        let visible = scroll.contentView.bounds, scale = bounds.height / document.frame.height
        Look.body.setFill()
        NSRect(x: 0, y: visible.minY * scale, width: bounds.width - 1, height: max(3, visible.height * scale)).fill()
    }

    override func mouseDown(with event: NSEvent) { track(event) }
    override func rightMouseDown(with event: NSEvent) { track(event) }
    override func otherMouseDown(with event: NSEvent) { track(event) }

    private func track(_ down: NSEvent) {
        let button = MouseButton(down)
        var y = convert(down.locationInWindow, from: nil).y
        step(button, y)
        NSEvent.startPeriodicEvents(afterDelay: 0.3, withPeriod: 0.08)
        defer { NSEvent.stopPeriodicEvents() }
        let events: NSEvent.EventTypeMask = [.leftMouseUp, .rightMouseUp, .otherMouseUp, .leftMouseDragged, .rightMouseDragged,
                                             .otherMouseDragged, .periodic]
        while let event = window?.nextEvent(matching: events) {
            switch event.type {
            case .leftMouseUp, .rightMouseUp, .otherMouseUp: return
            case .periodic: if button != .middle { step(button, y) }
            default:
                y = convert(event.locationInWindow, from: nil).y
                if button == .middle { step(button, y) }
            }
        }
    }

    private func step(_ button: MouseButton, _ y: CGFloat) {
        guard let scroll, let document = scroll.documentView else { return }
        let clip = scroll.contentView, y = min(max(y, 0), bounds.height)
        let target = switch button {
        case .left: clip.bounds.minY - max(y, 14)
        case .right: clip.bounds.minY + max(y, 14)
        case .middle: y / max(1, bounds.height) * document.frame.height
        }
        clip.scroll(to: NSPoint(x: 0, y: min(max(0, target), max(0, document.frame.height - clip.bounds.height))))
        scroll.reflectScrolledClipView(clip)
    }
}

final class PaneView: NSView {
    /// The number the next window will have, for a shell that's started just before it.
    private(set) static var nextID = 1
    let id: Int
    let buffer: Buffer
    let tagView: TagView
    let body: PaneText
    let scroll = NSScrollView()
    private let bar = ScrollBar()
    private let box = BoxView()
    unowned let desk: Desk
    weak var column: ColumnView?
    private var listedWidth: CGFloat = 0

    override var isFlipped: Bool { true }

    init(buffer: Buffer, desk: Desk, tagRest: String = " Look ") {
        id = Self.nextID
        Self.nextID += 1
        self.buffer = buffer
        self.desk = desk
        tagView = TagView(desk: desk, box: box)
        body = PaneText.make(storage: buffer.storage, isTag: false, desk: desk)
        super.init(frame: .zero)
        body.pane = self
        body.delegate = self
        body.typingAttributes = buffer.attributes
        tagView.text.pane = self
        tagView.onEdit = { [weak self] in self?.tagEdited() }
        scroll.documentView = body
        scroll.hasVerticalScroller = false
        scroll.hasHorizontalScroller = false
        scroll.verticalScrollElasticity = .none
        scroll.borderType = .noBorder
        // Otherwise a window at the bottom has its text moved in, to clear the round corner.
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentView.automaticallyAdjustsContentInsets = false
        scroll.backgroundColor = Look.body
        bar.scroll = scroll
        scroll.contentView.postsBoundsChangedNotifications = true
        body.postsFrameChangedNotifications = true
        for (name, object) in [(NSView.boundsDidChangeNotification, scroll.contentView as NSView),
                               (NSView.frameDidChangeNotification, body as NSView)] {
            NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: name, object: object)
        }
        box.onClick = { [weak self] button in self.map { $0.column?.enlarge($0, button) } }
        box.onDrag = { [weak self] point in self.map { $0.desk.drop($0, at: point) } }
        addSubview(tagView)
        addSubview(bar)
        addSubview(scroll)
        buffer.add(self)
        tagView.set(buffer.name + Tag.commands(canUndo: false, canRedo: false, dirty: false, folder: buffer.isFolder) + "|" + tagRest)
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func scrolled(_ notification: Notification) { bar.needsDisplay = true }

    // MARK: - Tag

    private func tagEdited() {
        buffer.rename(Tag.name(in: tagView.string))
        column?.arrange()
    }

    /// Brings the name and commands in the tag up to date.
    func refreshTag() {
        let commands = Tag.commands(canUndo: buffer.undo.canUndo && !buffer.isFolder, canRedo: buffer.undo.canRedo && !buffer.isFolder,
                                    dirty: buffer.dirty, folder: buffer.isFolder)
        box.filled = buffer.dirty
        var changed = false
        if Tag.name(in: tagView.string) != buffer.name {
            tagView.change(Tag.nameRange(in: tagView.string as NSString), to: buffer.name)
            changed = true
        }
        if let repair = Tag.repair(tagView.string, commands: commands) {
            tagView.change(repair.range, to: repair.text)
            changed = true
        }
        if changed { column?.arrange() }
    }

    /// What's been written to the right of the bar.
    var tagRest: String {
        let tag = tagView.string as NSString
        return Tag.bar(in: tag).map { tag.substring(from: $0 + 1) } ?? " Look "
    }

    // MARK: - Layout

    func leastHeight(at width: CGFloat) -> CGFloat { tagView.height(at: width) + Look.lineWidth }

    /// How far down the body its text goes.
    var usedHeight: CGFloat {
        guard let layout = body.layoutManager, let container = body.textContainer else { return 0 }
        // Laying out all of a long file just to learn it's longer than the window is slow.
        guard buffer.text.length < 20_000 else { return .greatestFiniteMagnitude }
        layout.ensureLayout(for: container)
        return layout.usedRect(for: container).height
    }

    func arrange() {
        let tagHeight = tagView.height(at: bounds.width)
        tagView.frame = NSRect(x: 0, y: 0, width: bounds.width, height: tagHeight)
        tagView.arrange()
        let top = tagHeight + Look.lineWidth, height = max(0, bounds.height - top - Look.lineWidth)
        bar.frame = NSRect(x: 0, y: top, width: Look.barWidth, height: height)
        scroll.frame = NSRect(x: Look.barWidth, y: top, width: max(20, bounds.width - Look.barWidth), height: height)
        bar.isHidden = height < 1
        scroll.isHidden = height < 1
        let size = scroll.contentSize
        // Clicking below the last line should reach the text too.
        body.minSize = NSSize(width: 0, height: size.height)
        if body.frame.width != size.width { body.setFrameSize(NSSize(width: size.width, height: max(body.frame.height, size.height))) }
        body.sizeToFit()
        bar.needsDisplay = true
        needsDisplay = true
        if buffer.panes.first === self { buffer.win?.fit(size) }
        if buffer.isFolder, abs(listedWidth - size.width) > 1, buffer.panes.first === self { list(width: size.width) }
    }

    /// Lays a folder's names out in columns to suit the width.
    func list(width: CGFloat? = nil) {
        guard let names = buffer.listing else { return }
        let width = width ?? scroll.contentSize.width, font = Look.font(fixed: buffer.fixed)
        listedWidth = width
        let tab = Double(Look.width(of: "0", in: font)) * Double(buffer.tab)
        buffer.fill(Folder.columns(names, width: Double(width) - 10, tab: tab) { Double(Look.width(of: $0, in: font)) })
    }

    override func draw(_ dirtyRect: NSRect) {
        Look.line.setFill()
        bounds.fill()
    }
}

extension PaneView: NSTextViewDelegate {
    func undoManager(for view: NSTextView) -> UndoManager? { buffer.undo }
    func textViewDidChangeSelection(_ notification: Notification) { desk.selectionChanged(in: body) }
}

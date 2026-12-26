// PaneText — the text of a tag or a window's body, and what the mouse does in it. The left
// button selects, the middle one runs what it's on, and the right one looks it up. On a
// trackpad, Option makes a click the middle button and Command, or two fingers, the right.
// With the left button still down, the others cut and paste: middle cuts, right pastes,
// and one after the other copies. Pressing Option or Command does the same there.

import AppKit

enum MouseButton { case left, middle, right

    init(_ event: NSEvent) {
        switch event.type {
        case .rightMouseDown: self = .right
        case .otherMouseDown: self = .middle
        default:
            self = event.modifierFlags.contains(.option) ? .middle
                : !event.modifierFlags.isDisjoint(with: [.command, .control]) ? .right : .left
        }
    }
}

/// Shows the selection in its own colour in every window, not grey in all but the one
/// that has the keyboard.
final class PaneLayout: NSLayoutManager {
    var selection = NSColor.selectedTextBackgroundColor
    /// The colours of a sweep, the only others it's asked to draw with.
    var sweeps: [NSColor] = []

    override func fillBackgroundRectArray(_ rects: UnsafePointer<NSRect>, count: Int,
                                          forCharacterRange range: NSRange, color: NSColor) {
        var color = color
        if !sweeps.contains(color) {
            color = selection
            color.setFill()
        }
        super.fillBackgroundRectArray(rects, count: count, forCharacterRange: range, color: color)
    }
}

final class PaneText: NSTextView {
    weak var desk: Desk?
    /// The window it's in, or nil for the tag of a column or of the whole desk.
    weak var pane: PaneView?
    weak var column: ColumnView?
    private(set) var isTag = false
    /// Where what's been typed since the last click starts, for Escape to select.
    private var typedFrom: Int?

    static func make(storage: NSTextStorage, isTag: Bool, desk: Desk) -> PaneText {
        _ = Pieces.separate
        let layout = PaneLayout()
        layout.selection = isTag ? Look.tagSelection : Look.bodySelection
        layout.sweeps = [Look.execute, Look.find]
        layout.allowsNonContiguousLayout = !isTag
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        container.lineFragmentPadding = 4
        layout.addTextContainer(container)
        let view = PaneText(frame: NSRect(x: 0, y: 0, width: 100, height: 20), textContainer: container)
        view.isTag = isTag
        view.desk = desk
        view.minSize = .zero
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        view.isVerticallyResizable = !isTag
        view.isHorizontallyResizable = false
        view.textContainerInset = NSSize(width: 0, height: isTag ? 2 : 1)
        view.backgroundColor = isTag ? Look.tag : Look.body
        view.insertionPointColor = Look.text
        view.selectedTextAttributes = [.backgroundColor: layout.selection]
        view.isRichText = false
        view.importsGraphics = false
        view.allowsUndo = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.isAutomaticLinkDetectionEnabled = false
        view.isAutomaticDataDetectionEnabled = false
        view.isAutomaticTextCompletionEnabled = false
        view.isContinuousSpellCheckingEnabled = false
        view.isGrammarCheckingEnabled = false
        view.smartInsertDeleteEnabled = false
        view.inlinePredictionType = .no
        return view
    }

    override func makeTouchBar() -> NSTouchBar? { nil }
    override func menu(for event: NSEvent) -> NSMenu? { nil }

    var text: NSString { (textStorage?.mutableString ?? "") as NSString }
    var selectedText: String { text.substring(with: selectedRange()) }

    override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became { desk?.activated(self) }
        return became
    }

    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        if Settings.typingFollowsPointer, NSEvent.pressedMouseButtons == 0, window?.isKeyWindow == true,
           window?.firstResponder !== self {
            window?.makeFirstResponder(self)
        }
    }

    // MARK: - Editing

    /// Replaces a range as an edit that can be undone, whichever view has the keyboard.
    func replace(_ range: NSRange, with new: String) {
        // Only here, where there is a change: a step with nothing in it would still take an Undo.
        if !isTag, let buffer = pane?.buffer, buffer.scripted {
            buffer.scripted = false
            return buffer.undo.step { replace(range, with: new) }
        }
        guard shouldChangeText(in: range, replacementString: new) else { return }
        textStorage?.replaceCharacters(in: range, with: NSAttributedString(string: new, attributes: typingAttributes))
        didChangeText()
        breakUndoCoalescing()
    }

    func select(_ range: NSRange, scrolling: Bool = true) {
        setSelectedRange(range)
        typedFrom = nil
        if scrolling { reveal(range) }
    }

    /// Scrolls so a range shows, about a third of the way down if it was out of sight.
    func reveal(_ range: NSRange) {
        guard !isTag, let scroll = enclosingScrollView, let layout = layoutManager else { return }
        let rect = rect(of: NSRange(location: range.location, length: 0))
        let visible = scroll.contentView.bounds
        guard rect.minY < visible.minY || rect.maxY > visible.maxY else { return }
        layout.ensureLayout(forCharacterRange: NSRange(location: 0, length: min(range.location + 2000, text.length)))
        let y = self.rect(of: NSRange(location: range.location, length: 0)).minY - visible.height / 3
        scroll.contentView.scroll(to: NSPoint(x: 0, y: max(0, min(y, max(0, frame.height - visible.height)))))
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    /// The box round the first line of a range, or the insertion point there.
    func rect(of range: NSRange) -> NSRect {
        guard let layout = layoutManager, let container = textContainer else { return .zero }
        let origin = textContainerOrigin
        if range.location >= text.length {
            layout.ensureLayout(for: container)
            let extra = layout.extraLineFragmentRect
            if extra.height > 0 { return extra.offsetBy(dx: origin.x, dy: origin.y) }
            guard text.length > 0 else { return NSRect(x: origin.x, y: origin.y, width: 1, height: 16) }
        }
        let place = min(range.location, text.length - 1)
        let glyphs = layout.glyphRange(forCharacterRange: NSRange(location: place, length: 1), actualCharacterRange: nil)
        return layout.boundingRect(forGlyphRange: glyphs, in: container).offsetBy(dx: origin.x, dy: origin.y)
    }

    /// Puts the selection back after a change in the text before `place`, or at it, that
    /// wasn't typed here.
    func moved(_ selection: NSRange, from place: Int, by growth: Int) {
        func now(_ old: Int) -> Int { min(max(0, old >= place ? old + growth : old), text.length) }
        let start = now(selection.location)
        setSelectedRange(NSRange(location: start, length: max(0, now(selection.upperBound) - start)))
        typedFrom = typedFrom.map(now)
    }

    /// The shell in this window, if it's a win one and not its tag.
    private var win: Win? { isTag ? nil : pane?.buffer.win }

    /// Everything typed, pasted or dropped comes by here first, so a password stops here.
    override func shouldChangeText(in range: NSRange, replacementString new: String?) -> Bool {
        if let new, win?.hides(new) == true { return false }
        return super.shouldChangeText(in: range, replacementString: new)
    }

    override func deleteBackward(_ sender: Any?) {
        if win?.hidesBackspace() != true { super.deleteBackward(sender) }
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        if typedFrom == nil { typedFrom = selectedRange().location }
        super.insertText(string, replacementRange: replacementRange)
    }

    override func insertTab(_ sender: Any?) {
        if win?.tabbed(in: self) != true { super.insertTab(sender) }
    }

    override func insertNewline(_ sender: Any?) {
        if let win, win.returned(in: self) { return }
        guard let pane, !isTag, pane.buffer.indents else { return super.insertNewline(sender) }
        // Start the new line under the old one.
        let cursor = selectedRange().location, start = Lines.start(from: cursor, in: text)
        let line = text.substring(with: NSRange(location: start, length: cursor - start))
        insertText("\n" + line.prefix { $0 == " " || $0 == "\t" }, replacementRange: selectedRange())
    }

    override func keyDown(with event: NSEvent) {
        // Escape selects what was just typed, ready to run or look up, or cuts what's selected.
        if event.keyCode == 53, !hasMarkedText() {
            if selectedRange().length > 0 {
                cut(nil)
            } else if let typed = typedText {
                setSelectedRange(typed)
            }
            return
        }
        if let win, event.modifierFlags.intersection([.control, .command, .option]) == .control, !hasMarkedText(),
           win.control(event.charactersIgnoringModifiers?.lowercased() ?? "", in: self) { return }
        super.keyDown(with: event)
    }

    /// What's been typed since the last click, up to the cursor.
    private var typedText: NSRange? {
        guard let from = typedFrom, from < selectedRange().location else { return nil }
        return NSRange(location: from, length: selectedRange().location - from)
    }

    /// What a keyboard command works on: the selection or, in a tag, what was just typed;
    /// nil for whatever is at the cursor.
    var keyboardRange: NSRange? {
        if selectedRange().length > 0 { return selectedRange() }
        return isTag ? typedText : nil
    }

    // MARK: - Mouse

    /// Where a click lands: the gap between characters nearest it.
    private func gap(_ event: NSEvent) -> Int {
        characterIndexForInsertion(at: convert(event.locationInWindow, from: nil))
    }

    /// The character under the pointer, or nil if it's on blank paper, so a click out
    /// beyond the end of a line doesn't run the word that happens to end it.
    private func character(under event: NSEvent) -> Int? {
        guard let layout = layoutManager, let container = textContainer, text.length > 0 else { return nil }
        var point = convert(event.locationInWindow, from: nil)
        point.x -= textContainerOrigin.x
        point.y -= textContainerOrigin.y
        let glyph = layout.glyphIndex(for: point, in: container)
        let line = layout.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
        guard line.insetBy(dx: -3, dy: 0).contains(point) else { return nil }
        return layout.characterIndexForGlyph(at: glyph)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let button = MouseButton(event)
        if button == .left { selectWithMouse(event) } else { sweep(button, event) }
    }

    override func rightMouseDown(with event: NSEvent) { sweep(.right, event) }
    override func otherMouseDown(with event: NSEvent) {
        if event.buttonNumber == 2 { sweep(.middle, event) } else { super.otherMouseDown(with: event) }
    }
    override func rightMouseUp(with event: NSEvent) {}
    override func otherMouseUp(with event: NSEvent) {}
    override func rightMouseDragged(with event: NSEvent) {}
    override func otherMouseDragged(with event: NSEvent) {}

    private func selectWithMouse(_ down: NSEvent) {
        breakUndoCoalescing()
        typedFrom = nil
        let clicks = down.clickCount
        var anchor = NSRange(location: gap(down), length: 0)
        func unit(_ place: Int) -> NSRange {
            switch clicks {
            case 1: NSRange(location: place, length: 0)
            case 2: Plumb.doubleClick(at: place, in: text)
            default: Lines.whole(NSRange(location: place, length: 0), in: text)
            }
        }
        if down.modifierFlags.contains(.shift) {
            // Shift moves the end of the selection nearer the click.
            let old = selectedRange()
            let far = anchor.location < old.location + old.length / 2 ? old.upperBound : old.location
            anchor = NSRange(location: far, length: 0)
            setSelectedRange(NSUnionRange(anchor, NSRange(location: gap(down), length: 0)))
        } else {
            anchor = unit(anchor.location)
            setSelectedRange(anchor)
        }

        var flags = down.modifierFlags, chorded = false
        NSEvent.startPeriodicEvents(afterDelay: 0.1, withPeriod: 0.05)
        defer { NSEvent.stopPeriodicEvents() }
        var last = down
        let events: NSEvent.EventTypeMask = [.leftMouseDragged, .leftMouseUp, .rightMouseDown, .rightMouseUp, .rightMouseDragged,
                                             .otherMouseDown, .otherMouseUp, .otherMouseDragged, .flagsChanged, .periodic]
        while let event = window?.nextEvent(matching: events) {
            switch event.type {
            case .leftMouseUp:
                return
            case .leftMouseDragged, .periodic:
                if event.type == .leftMouseDragged { last = event }
                // After a chord the text has moved, so the drag means nothing any more.
                guard !chorded, last !== down else { continue }
                if event.type == .periodic, !autoscroll(with: last) { continue }
                let end = unit(gap(last))
                setSelectedRange(NSUnionRange(anchor, end), affinity: .downstream, stillSelecting: true)
            case .otherMouseDown where event.buttonNumber == 2:
                chorded = true
                cut(nil)
            case .rightMouseDown:
                chorded = true
                pasteSelecting()
            case .flagsChanged:
                let pressed = event.modifierFlags.subtracting(flags)
                flags = event.modifierFlags
                if pressed.contains(.option) {
                    chorded = true
                    cut(nil)
                } else if pressed.contains(.command) {
                    chorded = true
                    pasteSelecting()
                }
            default:
                break
            }
        }
    }

    /// Pastes and leaves what was pasted selected, so a cut and paste chord copies.
    func pasteSelecting() {
        guard let new = NSPasteboard.general.string(forType: .string) else { return }
        let start = selectedRange().location, version = pane?.buffer.version
        replace(selectedRange(), with: new)
        // Nothing changed if it was a password.
        if !isTag, pane?.buffer.version == version { return }
        setSelectedRange(NSRange(location: start, length: (new as NSString).length))
    }

    override func cut(_ sender: Any?) {
        guard selectedRange().length > 0 else { return }
        copy(sender)
        replace(selectedRange(), with: "")
    }

    override func copy(_ sender: Any?) {
        guard selectedRange().length > 0 else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(selectedText, forType: .string)
    }

    /// Follows button 2 or 3 until it comes up, showing in its colour what it would act on,
    /// then acts. Pressing another button first, or Escape, calls it off; except that the
    /// left button with the middle one down, or Shift, hands the selection to the command.
    private func sweep(_ button: MouseButton, _ down: NSEvent) {
        breakUndoCoalescing()
        let start = gap(down), under = character(under: down)
        let backward = button == .right && down.modifierFlags.contains(.shift)
        var argument = button == .middle && down.modifierFlags.contains(.shift)
        var range = NSRange(location: start, length: 0), cancelled = false
        let color = button == .middle ? Look.execute : Look.find
        let preview = under.flatMap { desk?.expansion(for: button, at: $0, in: self) }
        highlight(preview, color)

        var going = true
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
                                             .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged, .keyDown]
        while going, let event = window?.nextEvent(matching: events) {
            switch (event.type, down.type) {
            case (.leftMouseUp, .leftMouseDown), (.rightMouseUp, .rightMouseDown), (.otherMouseUp, .otherMouseDown):
                going = false
            case (.leftMouseDragged, .leftMouseDown), (.rightMouseDragged, .rightMouseDown), (.otherMouseDragged, .otherMouseDown):
                autoscroll(with: event)
                range = NSUnionRange(NSRange(location: start, length: 0), NSRange(location: gap(event), length: 0))
                highlight(cancelled ? nil : range.length > 0 ? range : preview, color)
            case (.leftMouseDown, .otherMouseDown):
                argument = true
            case (.leftMouseDown, _), (.rightMouseDown, _), (.otherMouseDown, _):
                cancelled = true
                highlight(nil, color)
            case (.keyDown, _):
                if event.keyCode == 53 {
                    cancelled = true
                    highlight(nil, color)
                }
            default:
                break
            }
        }
        highlight(nil, color)
        guard !cancelled else { return }
        let inSelection = range.length == 0 && under.map { NSLocationInRange($0, selectedRange()) } ?? false
        guard let target = range.length > 0 ? range : preview else { return }
        if button == .middle {
            desk?.execute(text.substring(with: target), in: self, argument: argument ? desk?.lastSelection : nil)
        } else {
            desk?.look(target, clicked: range.length > 0 || inSelection ? nil : under, in: self, backward: backward,
                       jumping: !(isTag && inSelection))
        }
    }

    private func highlight(_ range: NSRange?, _ color: NSColor) {
        guard let layout = layoutManager else { return }
        let all = NSRange(location: 0, length: text.length)
        layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: all)
        layout.removeTemporaryAttribute(.foregroundColor, forCharacterRange: all)
        if let range, range.length > 0 {
            layout.addTemporaryAttributes([.backgroundColor: color, .foregroundColor: NSColor.white], forCharacterRange: range)
        }
        displayIfNeeded()
    }

    // MARK: - Drops

    /// Files dropped on the text open, rather than having their paths typed in.
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        guard !urls.isEmpty else { return super.performDragOperation(sender) }
        for url in urls { desk?.open(url.path, in: column ?? pane?.column) }
        return true
    }
}

// The three-button mouse, for the document and the tag line: a text view that follows the
// middle and right buttons and says what they were dragged over.

import AppKit

enum MouseButton { case middle, right }

class MouseTextView: NSTextView {
    /// Called when a button comes up. The range is what it was dragged over, empty for a click.
    func swept(_ button: MouseButton, _ range: NSRange, from down: NSEvent) {}

    /// What a click with a button would act on, to show while it's down.
    func preview(_ button: MouseButton, from down: NSEvent) -> NSRange? { nil }

    override func otherMouseDown(with event: NSEvent) {
        if event.buttonNumber == 2 { sweep(.middle, event) } else { super.otherMouseDown(with: event) }
    }

    /// Control-click still brings up the menu, which it asks for in its own way.
    override func rightMouseDown(with event: NSEvent) { sweep(.right, event) }

    /// Follows a button until it's up, showing what it's dragged over, red for running and
    /// green for looking. Escape or another button calls it off.
    func sweep(_ button: MouseButton, _ down: NSEvent) {
        breakUndoCoalescing()
        func gap(_ event: NSEvent) -> Int { characterIndexForInsertion(at: convert(event.locationInWindow, from: nil)) }
        let start = gap(down), color: NSColor = button == .middle ? .systemRed : .systemGreen
        var range = NSRange(location: start, length: 0), cancelled = false
        // A hand moves the mouse a little in clicking, which isn't a drag.
        var isDrag = false
        let clicked = preview(button, from: down)
        highlight(clicked, color)
        defer { highlight(nil, color) }
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
                                             .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged, .keyDown]
        following: while let event = window?.nextEvent(matching: events) {
            switch (event.type, down.type) {
            case (.leftMouseUp, .leftMouseDown), (.rightMouseUp, .rightMouseDown), (.otherMouseUp, .otherMouseDown):
                break following
            case (.leftMouseDragged, .leftMouseDown), (.rightMouseDragged, .rightMouseDown), (.otherMouseDragged, .otherMouseDown):
                isDrag = isDrag || hypot(event.locationInWindow.x - down.locationInWindow.x,
                                         event.locationInWindow.y - down.locationInWindow.y) >= 4
                guard isDrag else { continue }
                autoscroll(with: event)
                let end = gap(event)
                range = NSRange(location: min(start, end), length: abs(end - start))
                highlight(cancelled ? nil : range.length > 0 ? range : clicked, color)
            case (.leftMouseDown, _), (.rightMouseDown, _), (.otherMouseDown, _):
                cancelled = true
                highlight(nil, color)
            case (.keyDown, _) where event.keyCode == 53:
                cancelled = true
                highlight(nil, color)
            default: break
            }
        }
        if !cancelled { swept(button, range, from: down) }
    }

    private func highlight(_ range: NSRange?, _ color: NSColor) {
        guard let layoutManager else { return }
        let all = NSRange(location: 0, length: (string as NSString).length)
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: all)
        layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: all)
        if let range, range.length > 0 {
            layoutManager.addTemporaryAttributes([.backgroundColor: color, .foregroundColor: NSColor.white], forCharacterRange: range)
        }
        displayIfNeeded()
    }

    /// The character under the pointer, or the nearest one, and whether it's really on it.
    func character(under event: NSEvent) -> (index: Int, onText: Bool) {
        guard let layoutManager, let textContainer, layoutManager.numberOfGlyphs > 0 else { return (0, false) }
        var place = convert(event.locationInWindow, from: nil)
        place.x -= textContainerOrigin.x
        place.y -= textContainerOrigin.y
        let glyph = layoutManager.glyphIndex(for: place, in: textContainer)
        let line = layoutManager.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
        return (layoutManager.characterIndexForGlyph(at: glyph), line.insetBy(dx: -3, dy: 0).contains(place))
    }
}

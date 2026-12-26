// The editor: an AppKit text view, since SwiftUI's TextEditor can't colour its text.

import SwiftUI
import AppKit

struct EditorView: View {
    @ObservedObject var document: MarkdownDocument
    let file: URL?
    @StateObject private var model = EditorModel()
    @Environment(\.undoManager) private var undoManager
    @Environment(\.openDocument) private var openDocument
    @AppStorage("fontSize") private var fontSize = 13.0
    @AppStorage("monospaced") private var monospaced = true
    @AppStorage("accent", store: Accent.defaults) private var accent = Accent.orange

    var body: some View {
        VStack(spacing: 0) {
            TagLine(model: model, theme: MarkdownTheme(fontSize: fontSize, monospaced: monospaced, accent: accent.nsColor))
            MarkdownTextView(document: document, file: file, model: model, undoManager: undoManager,
                             theme: MarkdownTheme(fontSize: fontSize, monospaced: monospaced, accent: accent.nsColor))
                .frame(minWidth: 360, minHeight: 160)
        }
        .focusedSceneObject(model)
        .onAppear { model.openDocument = { try await openDocument(at: $0) } }
        .onDisappear { model.stop() }
    }
}

struct MarkdownTextView: NSViewRepresentable {
    let document: MarkdownDocument
    let file: URL?
    let model: EditorModel
    let undoManager: UndoManager?
    let theme: MarkdownTheme

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        // TextKit 1: with TextKit 2, the Find bar finds matches in the coloured text but
        // never highlights them or scrolls to them.
        _ = Pieces.separate
        let text = EditorTextView(usingTextLayoutManager: false)
        text.layoutManager?.allowsNonContiguousLayout = true
        text.minSize = .zero
        text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.documentView = text
        text.isRichText = false
        text.allowsUndo = true
        text.usesFindBar = true
        text.isIncrementalSearchingEnabled = true
        // Smart quotes, dashes and the like rewrite Markdown's own punctuation.
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.isAutomaticTextReplacementEnabled = false
        text.isAutomaticSpellingCorrectionEnabled = false
        text.isAutomaticLinkDetectionEnabled = false
        text.isAutomaticDataDetectionEnabled = false
        text.smartInsertDeleteEnabled = false
        text.textContainerInset = NSSize(width: 18, height: 16)
        text.delegate = context.coordinator
        text.textStorage?.delegate = context.coordinator.highlighter
        context.coordinator.textView = text
        context.coordinator.model = model
        text.model = model
        model.text = text
        update(context.coordinator)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        update(context.coordinator)
    }

    private func update(_ coordinator: Coordinator) {
        guard let text = coordinator.textView, let storage = text.textStorage else { return }
        coordinator.undoManager = undoManager
        model.file = file
        let isPlain = file.map(EditorModel.isPlain) ?? false
        if coordinator.highlighter.theme != theme || coordinator.highlighter.isPlain != isPlain {
            coordinator.highlighter.isPlain = isPlain
            coordinator.highlighter.theme = theme
            text.typingAttributes = theme.baseAttributes
            coordinator.highlighter.highlightAll(storage)
        }
        // A new document object means the file was opened, or reverted or changed on disk.
        // A reload keeps the cursor where it was, as near as the new text allows.
        if coordinator.document !== document {
            let reload = coordinator.document != nil
            let cursor = reload ? min(text.selectedRange().location, (document.text as NSString).length) : 0
            coordinator.document = document
            text.string = document.text
            text.setSelectedRange(NSRange(location: cursor, length: 0))
            text.scrollRangeToVisible(NSRange(location: cursor, length: 0))
            model.version += 1
            if !reload { model.settle() }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        let highlighter = MarkdownHighlighter()
        weak var textView: NSTextView?
        var document: MarkdownDocument?
        var undoManager: UndoManager?
        weak var model: EditorModel?

        func textDidChange(_ notification: Notification) {
            guard let text = textView else { return }
            document?.text = text.string
            model?.version += 1
        }

        // Typing goes on the document's own undo stack, which is how it knows it's edited.
        func undoManager(for view: NSTextView) -> UndoManager? { undoManager }
    }
}

/// Takes the focus as it comes into its window, so Find works without a click first, even
/// in a window or tab that opens in the background.
final class EditorTextView: MouseTextView {
    weak var model: EditorModel?

    // No Touch Bar. On a Mac with one, AppKit refreshes the text view's formatting buttons
    // every time it lays out more text, converting the font of every coloured run as it
    // goes, which stalled scrolling and Find in a long file for seconds at a time.
    override func makeTouchBar() -> NSTouchBar? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.makeFirstResponder(self)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil { model?.keepPlace() }
    }

    // MARK: - Clicks

    /// Option is the middle button and Command the right one, as in Tagline. A drag with
    /// either still does what it always did (Option's selects a column).
    override func mouseDown(with event: NSEvent) {
        let held = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard event.clickCount == 1, let model, held == .command || held == .option else { return super.mouseDown(with: event) }
        let (index, onText) = character(under: event), selection = selectedRange()
        // This comes back once the button is up.
        super.mouseDown(with: event)
        guard let up = NSApp.currentEvent, hypot(up.locationInWindow.x - event.locationInWindow.x,
                                                 up.locationInWindow.y - event.locationInWindow.y) < 4 else { return }
        setSelectedRange(selection)
        if held == .option { model.runCommand(at: index, onText: onText, selection: selection) }
        else if onText { model.look(at: index, swept: NSLocationInRange(index, selection) ? selection : nil) }
    }

    /// The middle button runs a command written as code, the selection, or what it's dragged
    /// over; the right one opens or finds.
    override func swept(_ button: MouseButton, _ range: NSRange, from down: NSEvent) {
        guard let model else { return }
        let (index, onText) = character(under: down), selection = selectedRange()
        if button == .middle {
            if range.length > 0 { model.run((string as NSString).substring(with: range)) }
            else { model.runCommand(at: index, onText: onText, selection: selection) }
        } else if range.length > 0 || onText {
            let inside = NSLocationInRange(index, selection) ? selection : nil
            model.look(at: index, swept: range.length > 0 ? range : inside, backward: down.modifierFlags.contains(.shift))
        }
    }

    /// Replaces a range as one edit, which Undo takes back in one.
    func replace(_ range: NSRange, with new: String) {
        breakUndoCoalescing()
        guard shouldChangeText(in: range, replacementString: new) else { return }
        textStorage?.replaceCharacters(in: range, with: NSAttributedString(string: new, attributes: typingAttributes))
        didChangeText()
        breakUndoCoalescing()
    }

    /// Makes a change no click or key asked for a step of its own to undo.
    func step(_ change: () -> Void) {
        if let undoManager { undoManager.step(change) } else { change() }
    }

    func reveal(_ range: NSRange) {
        setSelectedRange(range)
        scrollRangeToVisible(range)
    }
}

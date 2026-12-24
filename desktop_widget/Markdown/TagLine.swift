// The tag line at the top of the window, after Acme's: a line of text to write commands in,
// any of which runs with a click, and under it what the last command wrote.

import SwiftUI
import AppKit

struct TagLine: View {
    static let shownKey = "tagLine"

    @ObservedObject var model: EditorModel
    let theme: MarkdownTheme
    @AppStorage(TagLine.shownKey) private var isShown = true
    /// More than this is slow to draw; Insert and Copy still take all of it.
    private static let mostShown = 20_000

    var body: some View {
        VStack(spacing: 0) {
            if isShown {
                HStack(spacing: 8) {
                    TagField(model: model, tag: model.tag, theme: theme)
                    if model.running != nil {
                        ProgressView().controlSize(.small)
                        Button("Stop") { model.stop() }.controlSize(.small)
                    }
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 5)
                Divider()
            }
            // Shown without the tag line too, since clicks in the text still run things.
            if !model.output.isEmpty {
                written
                Divider()
            }
        }
        .background(.bar)
    }

    private var written: some View {
        HStack(alignment: .top, spacing: 8) {
            ScrollView {
                Text(shown)
                    .font(.system(size: 12, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 160)
            .fixedSize(horizontal: false, vertical: true)
            Button("Insert") { model.insertOutput() }
                .help("Put this in the text, over the selection")
            Button("Copy") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(model.output, forType: .string)
            }
            Button("Clear") { model.clearOutput() }
        }
        .controlSize(.small)
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
    }

    private var shown: String {
        let text = model.output.trimmingCharacters(in: .newlines)
        return text.count > Self.mostShown ? text.prefix(Self.mostShown) + "\n… (Copy takes all of it)" : text
    }
}

/// As tall as its text, which wraps when it's long.
private struct TagField: NSViewRepresentable {
    let model: EditorModel
    /// Passed in so that a change to it measures the line again.
    let tag: String
    let theme: MarkdownTheme

    func makeCoordinator() -> Coordinator { Coordinator(model) }

    func makeNSView(context: Context) -> TagTextView {
        let view = TagTextView(usingTextLayoutManager: false)
        view.isRichText = false
        view.allowsUndo = true
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.isVerticallyResizable = false
        view.isHorizontallyResizable = false
        view.textContainer?.widthTracksTextView = true
        // They'd change what's typed in a command.
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.isContinuousSpellCheckingEnabled = false
        view.smartInsertDeleteEnabled = false
        view.setAccessibilityLabel("Tag line")
        view.model = model
        view.delegate = context.coordinator
        model.tagView = view
        return view
    }

    func updateNSView(_ view: TagTextView, context: Context) {
        if view.string != tag { view.string = tag }
        let font = theme.font()
        if view.font != font { view.font = font }
        view.textColor = .secondaryLabelColor
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView view: TagTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite, width > 0 else { return nil }
        let padding = view.textContainer?.lineFragmentPadding ?? 5
        // A stand-in for the end, so an empty line, or one ending in a space, has its height.
        let text = NSAttributedString(string: tag + "|", attributes: [.font: theme.font()])
        let needed = text.boundingRect(with: NSSize(width: max(1, width - 2 * padding), height: .greatestFiniteMagnitude),
                                       options: [.usesLineFragmentOrigin, .usesFontLeading])
        return CGSize(width: width, height: needed.height.rounded(.up) + 2)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        private let model: EditorModel
        /// Its own, so writing here doesn't mark the document as edited.
        private let undo = UndoManager()
        init(_ model: EditorModel) { self.model = model }

        func undoManager(for view: NSTextView) -> UndoManager? { undo }

        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            model.tag = view.string
        }

        /// It's one line, however it's pasted.
        func textView(_ view: NSTextView, shouldChangeTextIn range: NSRange, replacementString new: String?) -> Bool {
            guard let new, new.contains(where: \.isNewline) else { return true }
            view.insertText(new.split(whereSeparator: \.isNewline).joined(separator: " "), replacementRange: range)
            return false
        }

        func textView(_ view: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)): (view as? TagTextView)?.runAtCursor()
            case #selector(NSResponder.cancelOperation(_:)), #selector(NSResponder.insertTab(_:)): model.focusText()
            default: return false
            }
            return true
        }
    }
}

final class TagTextView: MouseTextView {
    weak var model: EditorModel?
    /// Where typing began since the last click or Return.
    private var typedFrom: Int?

    override func makeTouchBar() -> NSTouchBar? { nil }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        if typedFrom == nil { typedFrom = selectedRange().location }
        super.insertText(string, replacementRange: replacementRange)
    }

    override func becomeFirstResponder() -> Bool {
        typedFrom = nil
        return super.becomeFirstResponder()
    }

    /// Return runs the selection, or what was just typed, or the command at the cursor.
    func runAtCursor() {
        let text = string as NSString, selection = selectedRange()
        // What's typed next is another command.
        defer { typedFrom = nil }
        if selection.length > 0 {
            model?.run(text.substring(with: selection))
        } else if let from = typedFrom, from < selection.location {
            model?.run(text.substring(with: NSRange(location: from, length: selection.location - from)))
        } else if let command = Prompt.command(at: selection.location, in: string) {
            model?.run(text.substring(with: command))
        }
    }

    override func mouseDown(with event: NSEvent) {
        let held = event.modifierFlags.intersection([.command, .option, .control])
        if held == .option { return sweep(.middle, event) }
        if held == .command { return sweep(.right, event) }
        typedFrom = nil
        super.mouseDown(with: event)
    }

    override func preview(_ button: MouseButton, from down: NSEvent) -> NSRange? {
        let (index, onText) = character(under: down)
        guard onText else { return nil }
        if NSLocationInRange(index, selectedRange()) { return selectedRange() }
        // A click for looking wants a file name or link, which a command's characters cover.
        return button == .middle ? Prompt.command(at: index, in: string) : Plumb.command(at: index, in: string as NSString)
    }

    override func swept(_ button: MouseButton, _ range: NSRange, from down: NSEvent) {
        guard let target = range.length > 0 ? range : preview(button, from: down) else { return }
        let wanted = (string as NSString).substring(with: target)
        if button == .middle { model?.run(wanted) } else {
            model?.clearOutput()
            model?.look(for: wanted, backward: down.modifierFlags.contains(.shift))
        }
    }
}

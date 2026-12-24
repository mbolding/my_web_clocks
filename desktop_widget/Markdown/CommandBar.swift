// The command line at the foot of the window, and above it what the last command wrote.

import SwiftUI
import AppKit

struct CommandBar: View {
    @ObservedObject var model: EditorModel
    /// More than this is slow to draw; Insert and Copy still take all of it.
    private static let mostShown = 20_000

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            if !model.output.isEmpty {
                written
                Divider()
            }
            HStack(spacing: 8) {
                Image(systemName: "chevron.right").foregroundStyle(.secondary).accessibilityHidden(true)
                CommandField(model: model)
                if model.running != nil {
                    ProgressView().controlSize(.small)
                    Button("Stop") { model.stop() }
                }
                Button { model.hide() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Close the command line (Escape)")
                    .accessibilityLabel("Close the command line")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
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
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var shown: String {
        let text = model.output.trimmingCharacters(in: .newlines)
        return text.count > Self.mostShown ? text.prefix(Self.mostShown) + "\n… (Copy takes all of it)" : text
    }
}

/// An AppKit field, for the arrow keys, Escape and the lack of smart quotes.
private struct CommandField: NSViewRepresentable {
    @ObservedObject var model: EditorModel

    func makeCoordinator() -> Coordinator { Coordinator(model) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        field.placeholderString = ",x/colour/c/color/   |sort   2+2   27   g"
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.isAutomaticTextCompletionEnabled = false
        field.setAccessibilityLabel("Command line")
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.delegate = context.coordinator
        model.field = field
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        if field.stringValue != model.line { field.stringValue = model.line }
    }

    @MainActor
    final class Coordinator: NSObject, NSTextFieldDelegate {
        private let model: EditorModel
        init(_ model: EditorModel) { self.model = model }

        func controlTextDidBeginEditing(_ notification: Notification) {
            guard let editor = notification.userInfo?["NSFieldEditor"] as? NSTextView else { return }
            // They'd change what's typed in a command.
            editor.isAutomaticQuoteSubstitutionEnabled = false
            editor.isAutomaticDashSubstitutionEnabled = false
            editor.isAutomaticTextReplacementEnabled = false
            editor.isAutomaticSpellingCorrectionEnabled = false
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            model.line = field.stringValue
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                model.line = textView.string
                model.run()
                textView.selectAll(nil)
            case #selector(NSResponder.cancelOperation(_:)): model.hide()
            case #selector(NSResponder.moveUp(_:)): model.recall(-1)
            case #selector(NSResponder.moveDown(_:)): model.recall(1)
            default: return false
            }
            return true
        }
    }
}

// Note — a word at the right of the top tag on how the last command went. Its name is at
// the left only while it runs, which for most is too short a time to read, and one that
// writes nothing leaves no other sign that it ran.

import AppKit

final class NoteView: NSTextField {
    /// How long a note stays if nothing comes to replace it, in seconds.
    static let lasts = 20.0

    static func make() -> NoteView {
        let view = NoteView(labelWithString: "")
        view.lineBreakMode = .byTruncatingTail
        view.textColor = Look.text.withAlphaComponent(0.65)
        view.isHidden = true
        return view
    }

    // Clicks aren't for it, and it has nothing to run.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    /// The room it takes at the right of a tag this wide.
    func room(in width: CGFloat) -> CGFloat {
        isHidden ? 0 : min(ceil(intrinsicContentSize.width) + 12, width * 0.6)
    }
}

enum Clipboard {
    /// Why pbpaste would write nothing, which it doesn't say itself. Nil if there's
    /// something for it to write. This looks at the kinds of thing there, not at them.
    @MainActor static var whyNothing: String? {
        let board = NSPasteboard.general
        if #available(macOS 15.4, *), board.accessBehavior == .alwaysDeny {
            return "Tagline isn't allowed to read the clipboard; see Privacy & Security in System Settings"
        }
        if board.availableType(from: [.string, .rtf]) != nil { return nil }
        if board.types?.isEmpty != false { return "the clipboard is empty" }
        return board.availableType(from: [.png, .tiff]) != nil ? "the clipboard has a picture, not text" : "the clipboard has no text"
    }
}

extension Desk {
    /// Says how a command that has ended went.
    func note(_ command: ShellCommand, status: Int32?, wrote: Bool, replaced: Bool) {
        let how = if status != 0 { "failed, see +Errors" }
            else if wrote { replaced ? "done" : "done, see +Errors" }
            else if command.line == "pbpaste" { Clipboard.whyNothing ?? "the clipboard's text is empty" }
            else { "done, wrote nothing" }
        note("\(command.name): \(how)")
    }

    /// A line sent to a win window's shell. What it writes shows there, so there's only
    /// something to say if it's a pbpaste with nothing to write.
    func noteSent(_ line: String) {
        guard line.trimmingCharacters(in: .whitespacesAndNewlines) == "pbpaste", let why = Clipboard.whyNothing else { return }
        note("pbpaste: \(why)")
    }
}

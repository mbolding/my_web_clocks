// Clipboard — what's said after a pbpaste that writes nothing, which it doesn't explain itself.

import AppKit

enum Clipboard {
    /// Why pbpaste would write nothing. Nil if there's something for it to write. This looks
    /// at the kinds of thing there, not at them.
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
    /// If a line that was run is a pbpaste with nothing to write, says why in +Errors.
    func explain(_ line: String, in folder: String) {
        guard line.trimmingCharacters(in: .whitespacesAndNewlines) == "pbpaste", let why = Clipboard.whyNothing else { return }
        report("pbpaste: \(why)\n", in: folder, onNewLine: true)
    }
}

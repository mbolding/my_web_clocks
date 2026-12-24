// Help — the guide in Resources/Help.md, opened as a document so its examples can be clicked.
// It's a copy, since changing a file inside the app would break the app's signature.

import AppKit

@MainActor
enum Help {
    private static let copy = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Markdown Editor/Markdown Editor Help.md")

    static func open() {
        guard let guide = Bundle.main.url(forResource: "Help", withExtension: "md"),
              let text = try? String(contentsOf: guide, encoding: .utf8) else { return NSSound.beep() }
        if EditorModel.refresh(copy.resolvingSymlinksInPath(), with: text) { return }
        do {
            try FileManager.default.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: copy, atomically: true, encoding: .utf8)
        } catch { NSApp.presentError(error); return }
        NSDocumentController.shared.openDocument(withContentsOf: copy, display: true) { _, _, error in
            if let error { NSApp.presentError(error) }
        }
    }
}

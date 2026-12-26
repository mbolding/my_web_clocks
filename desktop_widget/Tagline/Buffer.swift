// Buffer — the text of a window and the file it belongs to. Windows made with Zerox share
// one, so an edit in either shows in both.

import AppKit

@MainActor
final class Buffer: NSObject {
    let storage = NSTextStorage()
    let undo = UndoManager()
    private(set) var panes: [PaneView] = []

    /// As the tag shows it, with ~ for the home folder.
    private(set) var name = ""
    /// The whole path, or nothing for a window without a name.
    var path: String { name.isEmpty ? "" : Names.path(name, in: Names.home + "/") }
    var folder: String { Names.folder(of: name) }
    /// The names in a folder, for a window that lists one.
    var listing: [String]?
    var isFolder: Bool { listing != nil }
    var isOutput: Bool { Names.isOutput(name) }

    /// The file as last read or written, and where from.
    private(set) var file = FileText(text: "")
    private(set) var filePath: String?
    private var saved: NSString = ""
    private(set) var dirty = false

    var fixed: Bool { didSet { restyle() } }
    var tab = 4 { didSet { restyle() } }
    var indents = true

    /// Goes up with every edit, so a command that took a while can tell if its text changed.
    private(set) var version = 0
    /// What was last warned about; asking again goes ahead.
    var warned: String?
    private var refreshing = false
    /// Set while a script's command runs, for its change to be a step of its own.
    var scripted = false
    /// The shell running in it, if it's a win window.
    var win: Win?

    init(name: String) {
        self.name = name
        fixed = Settings.fixedWidth || Names.isOutput(name)
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(edited), name: NSTextStorage.didProcessEditingNotification,
                                               object: storage)
        // Before the change is widened to whole paragraphs, to tell exactly where it was.
        NotificationCenter.default.addObserver(self, selector: #selector(willEdit), name: NSTextStorage.willProcessEditingNotification,
                                               object: storage)
    }

    var text: NSString { storage.mutableString }
    /// The text as it is now. The storage's own string goes on changing as the text does,
    /// even once it's been handed over, so anything kept has to be a copy.
    var snapshot: NSString { text.copy() as! NSString }
    var attributes: [NSAttributedString.Key: Any] { Look.attributes(fixed: fixed, tab: tab) }

    func add(_ pane: PaneView) { panes.append(pane) }

    func remove(_ pane: PaneView) {
        storage.removeLayoutManager(pane.body.layoutManager!)
        panes.removeAll { $0 === pane }
        // What's left to undo may lead back to the view that's gone.
        if !panes.isEmpty { undo.removeAllActions() } else {
            win?.terminal.hangUp()
            win = nil
        }
        refresh()
    }

    func restyle() {
        storage.setAttributes(attributes, range: NSRange(location: 0, length: storage.length))
        for pane in panes { pane.body.typingAttributes = attributes }
    }

    // MARK: - Changing it

    /// Puts text in without it being an edit to undo.
    func fill(_ text: String) {
        storage.setAttributedString(NSAttributedString(string: text, attributes: attributes))
        undo.removeAllActions()
        scheduleRefresh()
    }

    func append(_ text: String) {
        storage.append(NSAttributedString(string: text, attributes: attributes))
        // Undo keeps places in the text, but these are all before the end.
        scheduleRefresh()
    }

    /// Takes a file just read as what's here. `keeping` puts it in as an edit, for Get.
    func load(_ file: FileText, from path: String, keepingUndoIn pane: PaneView? = nil) {
        if let pane {
            pane.body.replace(NSRange(location: 0, length: storage.length), with: file.text)
        } else {
            fill(file.text)
        }
        markSaved(file, at: path)
    }

    /// Makes a change that no click or key asked for, such as a script's, one step to undo.
    /// The undo manager ends its steps only when an event comes, so left to itself it would
    /// run these together.
    func step(_ change: () -> Void) {
        guard undo.groupsByEvent else { return change() }
        while undo.groupingLevel > 0 { undo.endUndoGrouping() }
        undo.groupsByEvent = false
        undo.beginUndoGrouping()
        change()
        if undo.groupingLevel > 0 { undo.endUndoGrouping() }
        undo.groupsByEvent = true
        // It may think it still has a step open for the last event, so give it a new one.
        if let event = NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                                          context: nil, subtype: 0, data1: 0, data2: 0) {
            NSApp.postEvent(event, atStart: true)
        }
    }

    /// The file as it was when unsaved changes to it were put away for next time.
    func restore(saved file: FileText, at path: String, modified: Date?) {
        markSaved(file, at: path)
        self.file.modified = modified
        saved = file.text as NSString
        refresh()
    }

    func markSaved(_ file: FileText, at path: String) {
        self.file = file
        filePath = path
        saved = snapshot
        warned = nil
        refresh()
    }

    func rename(_ new: String) {
        guard new != name else { return }
        name = new
        warned = nil
        scheduleRefresh()
    }

    @objc private func willEdit(_ notification: Notification) {
        guard storage.editedMask.contains(.editedCharacters) else { return }
        win?.edited(storage.editedRange, growth: storage.changeInLength)
    }

    @objc private func edited(_ notification: Notification) {
        guard storage.editedMask.contains(.editedCharacters) else { return }
        version += 1
        scheduleRefresh()
    }

    /// The tags catch up once the edit is over, and once for a run of them.
    private func scheduleRefresh() {
        guard !refreshing else { return }
        refreshing = true
        DispatchQueue.main.async { [weak self] in
            self?.refreshing = false
            self?.refresh()
        }
    }

    func refresh() {
        let differs = text.length != saved.length || !text.isEqual(to: saved as String)
        let was = dirty
        dirty = !isFolder && !isOutput && (differs || filePath != nil && filePath != path)
        if was, !dirty { warned = nil }
        for pane in panes { pane.refreshTag() }
    }
}

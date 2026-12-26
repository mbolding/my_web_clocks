// Tagline — an editor after Rob Pike's Acme, from Plan 9: windows tiled in columns, each
// under a line of text whose words are its commands. The middle button runs any text and
// the right one opens or finds it, so files, compilers' complaints and shell commands are
// all worked by pointing at them. An ordinary Mac app with one window, a menu bar and a
// Dock icon. It's plain AppKit, since the mouse is most of it.

import AppKit

@main
@MainActor
enum TaglineApp {
    static func main() {
        // The tagline command, which scripts use, is this program too.
        if CommandLine.arguments.dropFirst().first == Remote.flag { exit(Remote.command(Array(CommandLine.arguments.dropFirst(2)))) }
        let app = NSApplication.shared, delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuItemValidation {
    private var window: NSWindow!
    private var desk: Desk!
    private var waiting: [URL] = []
    private var lastSession: Data?
    private var stopSignal: (any DispatchSourceSignal)?

    func applicationWillFinishLaunching(_ notification: Notification) {
        Settings.register()
        NSApp.mainMenu = makeMenu()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        desk = Desk()
        window = NSWindow(contentRect: desk.frame, styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
        window.title = "Tagline"
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.collectionBehavior = .fullScreenPrimary
        window.minSize = NSSize(width: 360, height: 240)
        window.appearance = NSAppearance(named: .aqua)
        window.acceptsMouseMovedEvents = true
        window.contentView = desk
        window.center()
        window.setFrameAutosaveName("Desk")
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()

        restoreSession()
        desk.startServing()
        desk.panes.first.map { _ = window.makeFirstResponder($0.body) }
        for url in waiting { desk.open(url.path) }
        waiting = []
        let timer = Timer(timeInterval: 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { _ = self?.keepSession() }
        }
        RunLoop.main.add(timer, forMode: .common)

        // build.sh, and so Widget Bar's Update from GitHub, stops a running app with a
        // signal. Quit properly then, so what was typed since the timer last went is kept.
        // The handler does nothing, rather than the signal being ignored, because commands
        // would inherit that and Kill couldn't stop them.
        signal(SIGTERM) { _ in }
        let stop = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        stop.setEventHandler { NSApp.terminate(nil) }
        stop.resume()
        stopSignal = stop
    }

    private func restoreSession() {
        guard FileManager.default.fileExists(atPath: Session.path) else { return desk.startAfresh() }
        do {
            desk.restore(try Session(path: Session.path))
            if desk.columns.isEmpty { desk.startAfresh() }
        } catch {
            // Keep what couldn't be read, since it may hold unsaved text.
            let aside = Session.path + ".unreadable"
            try? FileManager.default.removeItem(atPath: aside)
            try? FileManager.default.moveItem(atPath: Session.path, toPath: aside)
            desk.startAfresh()
            desk.report("The last session couldn't be read; it's kept as \(Names.shown(aside))\n")
        }
    }

    private func keepSession() -> Bool {
        let session = desk.session
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try? encoder.encode(session)
        if let data, data == lastSession { return true }
        do { try session.write(to: Session.path) } catch { return false }
        lastSession = data
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard desk != nil else { return waiting += urls }
        for url in urls where url.isFileURL { desk.open(url.path) }
        window.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let desk else { return .terminateNow }
        if !keepSession(), desk.buffers.contains(where: \.dirty) {
            let alert = NSAlert()
            alert.messageText = "Tagline couldn't put away your unsaved changes."
            alert.informativeText = "Quitting now loses them."
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Quit Anyway")
            if alert.runModal() == .alertFirstButtonReturn { return .terminateCancel }
        }
        for command in desk.running { command.kill() }
        for buffer in desk.buffers { buffer.win?.terminal.hangUp() }
        return .terminateNow
    }

    // MARK: - Menus

    private func makeMenu() -> NSMenu {
        let bar = NSMenu()
        func menu(_ title: String, _ items: [NSMenuItem]) {
            let menu = NSMenu(title: title)
            menu.items = items
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.submenu = menu
            bar.addItem(item)
            switch title {
            case "Window": NSApp.windowsMenu = menu
            case "Help": NSApp.helpMenu = menu
            default: break
            }
        }
        func item(_ title: String, _ action: Selector, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = .command,
                  toFirstResponder: Bool = false) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.keyEquivalentModifierMask = modifiers
            if !toFirstResponder { item.target = self }
            return item
        }
        func standard(_ title: String, _ action: Selector, _ key: String = "", _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
            item(title, action, key, modifiers, toFirstResponder: true)
        }
        let line = NSMenuItem.separator

        menu("Tagline", [
            standard("About Tagline", #selector(NSApplication.orderFrontStandardAboutPanel(_:))), line(),
            standard("Hide Tagline", #selector(NSApplication.hide(_:)), "h"),
            standard("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
            standard("Show All", #selector(NSApplication.unhideAllApplications(_:))), line(),
            standard("Quit Tagline", #selector(NSApplication.terminate(_:)), "q"),
        ])
        menu("File", [
            item("New", #selector(newWindow), "n"), item("New Column", #selector(newColumn), "n", [.command, .shift]),
            item("Open…", #selector(openFiles), "o"), line(),
            item("Close", #selector(closePane), "w"), item("Save", #selector(savePane), "s"),
            item("Save All", #selector(saveAll), "s", [.command, .option]),
        ])
        menu("Edit", [
            item("Undo", #selector(undoEdit), "z"), item("Redo", #selector(redoEdit), "z", [.command, .shift]), line(),
            standard("Cut", #selector(NSText.cut(_:)), "x"), standard("Copy", #selector(NSText.copy(_:)), "c"),
            standard("Paste", #selector(NSText.paste(_:)), "v"), standard("Select All", #selector(NSText.selectAll(_:)), "a"), line(),
            item("Find in Tag", #selector(goToTag), "f"), item("Edit Command", #selector(startEdit), "e"),
        ])
        menu("Run", [
            item("Run", #selector(run), "\r"), item("Run with Last Selection", #selector(runWithSelection), "\r", [.command, .shift]),
            item("Look", #selector(look), "l"), item("Look Back", #selector(lookBack), "l", [.command, .shift]), line(),
            item("Stop Commands", #selector(stopCommands), "."),
        ])
        menu("View", [
            item("Bigger", #selector(bigger), "+"), item("Smaller", #selector(smaller), "-"),
            item("Fixed-Width Font", #selector(toggleFixed), "t"),
            item("Start Windows in Fixed Width", #selector(toggleFixedWidth)), line(),
            item("Type Where the Pointer Is", #selector(toggleFollowing)),
            item("Pointer Jumps to What's Found", #selector(toggleJumping)), line(),
            standard("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f", [.command, .control]),
        ])
        menu("Window", [
            standard("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"), standard("Zoom", #selector(NSWindow.performZoom(_:))),
        ])
        menu("Help", [item("Tagline Guide", #selector(showGuide), "?")])
        return bar
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        guard desk != nil else { return false }
        let pane = desk.lastPane
        switch item.action {
        case #selector(toggleFixed):
            item.state = pane?.buffer.fixed == true ? .on : .off
            return pane != nil
        case #selector(toggleFixedWidth): item.state = Settings.fixedWidth ? .on : .off
        case #selector(toggleFollowing): item.state = Settings.typingFollowsPointer ? .on : .off
        case #selector(toggleJumping): item.state = Settings.pointerJumps ? .on : .off
        case #selector(undoEdit): return focused?.undoManager?.canUndo == true
        case #selector(redoEdit): return focused?.undoManager?.canRedo == true
        case #selector(stopCommands): return !desk.running.isEmpty
        case #selector(closePane), #selector(savePane), #selector(goToTag), #selector(startEdit): return pane != nil
        case #selector(run), #selector(runWithSelection), #selector(look), #selector(lookBack): return focused != nil
        default: break
        }
        return true
    }

    /// The text with the keyboard.
    private var focused: PaneText? { window?.firstResponder as? PaneText }

    /// Does what a command's word would if it were run from the window last used.
    private func command(_ word: String) {
        guard let view = desk.lastPane?.tagView.text ?? desk.tagView?.text else { return }
        desk.execute(word, in: view)
    }

    @objc private func newWindow() { command("New") }
    @objc private func newColumn() { command("Newcol") }
    @objc private func closePane() { command("Del") }
    @objc private func saveAll() { command("Putall") }
    @objc private func stopCommands() { command("Kill") }
    @objc private func toggleFixed() { command("Font") }
    @objc private func showGuide() { desk.help() }

    @objc private func openFiles() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        for url in panel.urls { desk.open(url.path) }
    }

    @objc private func savePane() {
        guard let pane = desk.lastPane else { return }
        let buffer = pane.buffer
        // A name that's only a folder is one New started and nobody finished.
        guard !buffer.isFolder, buffer.name.isEmpty || buffer.name.hasSuffix("/") else { return command("Put") }
        let panel = NSSavePanel()
        if !buffer.name.isEmpty { panel.directoryURL = URL(fileURLWithPath: buffer.path) }
        guard panel.runModal() == .OK, let url = panel.url else { return }
        buffer.rename(Names.shown(url.path))
        // The panel has already asked about writing over a file.
        if let disk = FileText.modified(url.path) { buffer.warned = "put \(url.path) \(disk.timeIntervalSince1970)" }
        desk.save(pane)
    }

    @objc private func undoEdit() { undo(redo: false) }
    @objc private func redoEdit() { undo(redo: true) }

    private func undo(redo: Bool) {
        guard let view = focused else { return }
        if !view.isTag, let pane = view.pane { return desk.undo(in: pane, redo: redo) }
        view.breakUndoCoalescing()
        if redo { view.undoManager?.redo() } else { view.undoManager?.undo() }
    }

    /// Puts the cursor at the end of the tag, ready to type something to find or run.
    @objc private func goToTag() {
        guard let tag = desk.lastPane?.tagView.text else { return }
        window.makeFirstResponder(tag)
        tag.select(NSRange(location: tag.text.length, length: 0))
        if let last = tag.text.length > 0 ? tag.text.substring(from: tag.text.length - 1) : nil, last != " " {
            tag.insertText(" ", replacementRange: tag.selectedRange())
            tag.select(tag.selectedRange())
        }
    }

    @objc private func startEdit() {
        goToTag()
        guard let tag = focused, tag.isTag else { return }
        tag.insertText("Edit ", replacementRange: tag.selectedRange())
    }

    @objc private func run() { runAtCursor(argument: nil) }
    @objc private func runWithSelection() { runAtCursor(argument: desk.lastSelection) }

    private func runAtCursor(argument: String?) {
        guard let view = focused else { return }
        guard let range = view.keyboardRange ?? Plumb.command(at: view.selectedRange().location, in: view.text) else { return }
        desk.execute(view.text.substring(with: range), in: view, argument: argument)
    }

    @objc private func look() { lookAtCursor(backward: false) }
    @objc private func lookBack() { lookAtCursor(backward: true) }

    private func lookAtCursor(backward: Bool) {
        guard let view = focused else { return }
        if let range = view.keyboardRange {
            desk.look(range, clicked: nil, in: view, backward: backward, jumping: false)
        } else {
            let cursor = view.selectedRange().location
            guard let range = desk.expansion(for: .right, at: cursor, in: view) else { return }
            desk.look(range, clicked: cursor, in: view, backward: backward, jumping: false)
        }
    }

    @objc private func bigger() { resize(1) }
    @objc private func smaller() { resize(-1) }

    private func resize(_ step: CGFloat) {
        Settings.fontSize += step
        desk.restyle()
    }

    @objc private func toggleFixedWidth() { Settings.fixedWidth.toggle() }
    @objc private func toggleFollowing() { Settings.typingFollowsPointer.toggle() }
    @objc private func toggleJumping() { Settings.pointerJumps.toggle() }
}

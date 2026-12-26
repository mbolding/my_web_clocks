// Win — a window with a shell running on in it, after Acme's win. The text up to a mark is
// what the shell wrote and what it's been sent; what you type goes after the mark, and is
// sent when you press Return. The rest is a window like any other, so old commands can be
// run again and what they print opened.

import AppKit

@MainActor
final class Win {
    let terminal: Terminal
    private unowned let buffer: Buffer
    /// Where the shell's text ends and yours, not sent yet, begins.
    private var mark: Int
    private var printed = Printed()
    /// Changes made here move the mark themselves.
    private var own = false
    /// A password as it's typed, which is never shown or kept.
    private var secret = ""
    private var held = Data()
    private var folder: String
    private var size = (columns: 0, rows: 0)
    private var checking = false
    /// The line whose choices Tab last listed.
    private var listed = ""

    /// The most text a window holds before it forgets the oldest.
    private static let most = 2_000_000

    init(_ terminal: Terminal, in buffer: Buffer) {
        (self.terminal, self.buffer) = (terminal, buffer)
        folder = buffer.folder
        mark = buffer.storage.length
        Thread.detachNewThread { [weak self] in
            // Waiting for each piece to be shown keeps it from running far ahead.
            let status = terminal.run { data in
                DispatchQueue.main.sync { MainActor.assumeIsolated { self?.show(data) } }
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.ended(status) } }
        }
    }

    static func name(_ program: String, in folder: String) -> String { Names.shown(folder) + "-" + program }

    // MARK: - From the shell

    private func show(_ data: Data) {
        // Don't move the text while an accent or the like is being composed in it.
        guard !buffer.panes.contains(where: { $0.body.hasMarkedText() }) else {
            if held.isEmpty { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in self?.showHeld() } }
            held.append(data)
            return
        }
        let change = printed.take(held + data)
        held = Data()
        insert(change.text, back: change.back)
        trim()
        if !hidesTyping { secret = "" }
        checkFolder()
    }

    private func showHeld() {
        let data = held
        held = Data()
        if !data.isEmpty { show(data) }
    }

    /// Puts text at the mark, in place of the last `back` characters before it.
    private func insert(_ text: String, back: Int = 0) {
        let back = min(back, mark)
        guard back > 0 || !text.isEmpty else { return }
        change(NSRange(location: mark - back, length: back), to: text)
        mark += (text as NSString).length - back
    }

    /// Changes the text without it being an edit to undo, with every cursor staying where
    /// it was in the text and a window that showed the end still showing it.
    private func change(_ range: NSRange, to text: String) {
        let views = buffer.panes.map { pane in
            (pane, pane.body.selectedRange(), pane.scroll.contentView.bounds.maxY >= pane.body.frame.maxY - 40)
        }
        for (pane, _, _) in views { pane.body.breakUndoCoalescing() }
        own = true
        buffer.storage.replaceCharacters(in: range, with: NSAttributedString(string: text, attributes: buffer.attributes))
        own = false
        // The places it remembers are no longer right.
        buffer.undo.removeAllActions()
        let growth = (text as NSString).length - range.length
        for (pane, selection, atEnd) in views {
            pane.body.moved(selection, from: range.upperBound, by: growth)
            if atEnd, selection.location >= range.upperBound { pane.body.scrollRangeToVisible(pane.body.selectedRange()) }
        }
    }

    private func trim() {
        guard buffer.storage.length > Self.most, mark > Self.most / 4 else { return }
        let end = Lines.start(from: Self.most / 4, in: buffer.text)
        change(NSRange(location: 0, length: end), to: "")
        mark -= end
    }

    /// The window is named for the folder the shell is in, so that the names it prints can
    /// be opened. Asked a moment after it writes, when it's had time to go there.
    private func checkFolder() {
        guard !checking else { return }
        checking = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self else { return }
            checking = false
            guard buffer.win === self, let now = terminal.folder, now != folder else { return }
            folder = now
            buffer.rename(Self.name(terminal.name, in: now))
        }
    }

    private func ended(_ status: Int32?) {
        guard buffer.win === self else { return }
        showHeld()
        buffer.win = nil
        guard let status else { return }
        let fresh = mark == 0 || buffer.text.character(at: mark - 1) == 10
        insert((fresh ? "" : "\n") + "\(terminal.name): ended" + (status == 0 ? "" : ", exit \(status)") + "\n")
    }

    // MARK: - To the shell

    /// Keeps the mark in its place in the text through an edit of yours.
    func edited(_ range: NSRange, growth: Int) {
        guard !own else { return }
        let end = range.upperBound - growth
        if end <= mark, range.location < mark { mark += growth }
        // One across the mark counts as the shell's text, so that nothing is sent by surprise.
        else if range.location < mark { mark = range.upperBound }
        mark = min(max(0, mark), buffer.storage.length)
    }

    private var hidesTyping: Bool {
        if terminal.hidesTyping { return true }
        let start = Lines.start(from: mark, in: buffer.text)
        guard mark - start < 300 else { return false }
        return Terminal.asksForPassword(buffer.text.substring(with: NSRange(location: start, length: mark - start)))
    }

    /// Whether something typed or pasted was a password's, and so is kept out of the window.
    func hides(_ typed: String) -> Bool {
        guard !typed.isEmpty, hidesTyping else { return false }
        secret += typed.filter { !$0.isNewline }
        return true
    }

    /// Takes a character off a password, if one is being typed.
    func hidesBackspace() -> Bool {
        guard !secret.isEmpty, hidesTyping else { return false }
        secret.removeLast()
        return true
    }

    /// Return: sends what's been typed. False if the cursor is up in the shell's text,
    /// where Return is only a new line.
    func returned(in view: PaneText) -> Bool {
        if hidesTyping {
            let line = secret + "\n"
            secret = ""
            printed.newLine()
            terminal.send(line, echoed: !terminal.hidesTyping)
            return true
        }
        guard view.selectedRange().location >= mark else { return false }
        let line = unsent + "\n"
        listed = ""
        change(NSRange(location: buffer.storage.length, length: 0), to: "\n")
        sent(in: view)
        terminal.send(line)
        view.desk?.explain(line, in: buffer.folder)
        return true
    }

    /// Tab: completes the file, folder or command being typed at the shell's prompt, or lists
    /// what it could be. False where a Tab is only a tab: in the shell's text, at the start
    /// of a line, and when something else, such as python3, is reading what you type.
    func tabbed(in view: PaneText) -> Bool {
        let cursor = view.selectedRange()
        guard cursor.length == 0, cursor.location > mark, !hidesTyping, terminal.isShellWaiting else { return false }
        let line = buffer.text.substring(with: NSRange(location: mark, length: cursor.location - mark))
        guard line.last?.isNewline == false, !line.allSatisfy(\.isWhitespace) else { return false }
        let environment = ProcessInfo.processInfo.environment
        guard let found = Completion.of(line, folder: terminal.folder ?? folder, home: Names.home, environment: environment,
                                        commandFolders: Completion.commandFolders(home: Names.home, environment: environment)) else {
            NSSound.beep()
            return true
        }
        if found.choices.isEmpty {
            var text = found.text
            // There may be a space there already.
            if text.hasSuffix(" "), cursor.location < buffer.text.length, buffer.text.character(at: cursor.location) == 32 { text.removeLast() }
            // An edit of its own, so Undo takes back the completion and leaves what was typed. If
            // that only needs adding to it's left alone, since Undo selects what it puts back.
            var range = NSRange(location: cursor.location - found.back, length: found.back)
            let typed = buffer.text.substring(with: range)
            if text.utf16.starts(with: typed.utf16) {
                text = String(decoding: text.utf16.dropFirst(found.back), as: UTF16.self)
                range = NSRange(location: cursor.location, length: 0)
            }
            view.breakUndoCoalescing()
            view.insertText(text, replacementRange: range)
            view.breakUndoCoalescing()
        } else if listed == line {
            NSSound.beep()
        } else {
            list(found.choices, after: line, in: view)
            listed = line
        }
        return true
    }

    /// Writes the choices under the line, and then the prompt again above what's typed.
    private func list(_ choices: [String], after line: String, in view: PaneText) {
        let font = Look.font(fixed: buffer.fixed), most = 200
        let tab = Double(Look.width(of: "0", in: font)) * Double(buffer.tab)
        var names = Folder.columns(Array(choices.prefix(most)), width: Double(view.bounds.width) - 10, tab: tab) { Double(Look.width(of: $0, in: font)) }
        if !names.hasSuffix("\n") { names += "\n" }
        if choices.count > most { names += "and \(choices.count - most) more\n" }
        let start = Lines.start(from: mark, in: buffer.text)
        let prompt = buffer.text.substring(with: NSRange(location: start, length: mark - start))
        insert(unsent + "\n" + names + prompt)
    }

    /// A control character: C interrupts what's running, Z suspends it, D ends its input.
    func control(_ key: String, in view: PaneText) -> Bool {
        guard let code = ["c": "\u{3}", "d": "\u{4}", "z": "\u{1A}", "\\": "\u{1C}"][key] else { return false }
        let line = unsent
        (secret, listed) = ("", "")
        sent(in: view)
        if key == "d", !line.isEmpty { terminal.send(line) }
        if key == "c" { terminal.interrupt() } else { terminal.send(code, echoed: false) }
        return true
    }

    /// Runs a line in the shell as if it had been typed, leaving what's half typed alone.
    func run(_ line: String) {
        insert(line + "\n")
        printed.newLine()
        terminal.send(line + "\n")
        buffer.panes.first?.desk.explain(line, in: buffer.folder)
    }

    private var unsent: String { buffer.text.substring(from: mark) }

    /// Everything there is now belongs to the shell.
    private func sent(in view: PaneText) {
        mark = buffer.storage.length
        printed.newLine()
        view.select(NSRange(location: mark, length: 0), scrolling: false)
        view.scrollRangeToVisible(view.selectedRange())
    }

    func fit(_ area: NSSize) {
        let font = Look.font(fixed: buffer.fixed)
        let columns = Int((area.width - 10) / max(1, Look.width(of: "0", in: font)))
        let rows = Int(area.height / max(1, font.boundingRectForFont.height))
        guard area.height > 1, (columns, rows) != size else { return }
        size = (columns, rows)
        terminal.resize(columns: columns, rows: rows)
    }
}

extension Desk {
    /// Opens a window with a shell in it, or a command that needs one, or starts a shell
    /// again in a window whose own has ended.
    func win(_ command: String, from pane: PaneView?, in folder: String, column: ColumnView?) {
        let last = pane?.buffer.name.split(separator: "/").last
        // A window whose shell has ended is used again.
        let reused = pane.flatMap { command.isEmpty && $0.buffer.win == nil && last?.hasPrefix("-") == true ? $0 : nil }
        let terminal: Terminal
        do {
            terminal = try Terminal(command, folder: folder, environment: ["winid": String(reused?.id ?? PaneView.nextID)])
        } catch {
            return report("win: \(error)\n", in: folder)
        }
        let window: PaneView
        if let reused {
            window = reused
            let text = reused.buffer.text
            if text.length > 0, text.character(at: text.length - 1) != 10 { reused.buffer.append("\n") }
            reused.buffer.undo.removeAllActions()
        } else {
            let buffer = Buffer(name: Win.name(terminal.name, in: folder))
            buffer.tab = 8
            buffer.indents = false
            window = add(buffer, in: column)
        }
        window.buffer.win = Win(terminal, in: window.buffer)
        window.arrange()
        self.window?.makeFirstResponder(window.body)
        window.body.select(NSRange(location: window.buffer.storage.length, length: 0))
    }
}

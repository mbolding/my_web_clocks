// Commands — what the middle button runs and the right button finds. A word that's one of
// the built-in commands does that, one of your own (see Words) does what you said it does,
// and anything else goes to the shell.

import AppKit

extension Desk {
    // MARK: - Button 2

    /// The text a bare click with a button would act on: the selection if it's inside it,
    /// or else the command, file name or word there.
    func expansion(for button: MouseButton, at index: Int, in view: PaneText) -> NSRange? {
        if NSLocationInRange(index, view.selectedRange()) { return view.selectedRange() }
        if button == .middle { return Plumb.command(at: index, in: view.text) }
        return Plumb.target(at: index, in: view.text, listing: isListing(view), resolve: resolver(for: view))?.1
    }

    func execute(_ text: String, in view: PaneText, argument: String? = nil, local: Bool = false,
                 environment: [String: String] = [:], expanded: Bool = false) {
        let line = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = line.split(maxSplits: 1, whereSeparator: \.isWhitespace).first.map(String.init) else { return }
        var rest = line.dropFirst(first.count).trimmingCharacters(in: .whitespaces)
        let typed = rest
        if let argument { rest += (rest.isEmpty ? "" : " ") + argument }
        let pane = subject(of: view)
        let column = view.pane?.column ?? view.column ?? lastColumn ?? columns.last
        let folder = view.pane?.buffer.folder ?? Names.home + "/"

        // Text run inside a win window is for its program, not one of your words or a sum.
        let forProgram = !local && !view.isTag && view.pane?.buffer.win != nil
        if !expanded, !forProgram, !line.contains(where: \.isNewline) {
            // What's selected, unless it's the command itself.
            let selected = pane?.body.selectedText ?? ""
            let taken = view === pane?.body && selected.trimmingCharacters(in: .whitespacesAndNewlines) == line ? nil : selected
            switch words.meaning(of: first, typed: typed, taken: taken, handed: argument, builtIn: Desk.builtIn.contains) {
            case .link(let url)?: return NSWorkspace.shared.open(url) ? () : report("\(first): nothing opens \(url.absoluteString)\n", in: folder)
            case .command(let command, let environment)?:
                // The shell in a win window can't be handed the selection this way.
                return execute(command, in: view, local: local || !environment.isEmpty, environment: environment, expanded: true)
            case .problem(let problem)?: return report(problem + "\n", in: folder)
            case nil: break
            }
            if argument == nil, let answer = Sum.answer(line) { return report("\(line) = \(answer)\n", in: folder) }
        }

        switch first {
        case "Cut": pane?.body.cut(nil)
        case "Snarf", "Copy": pane?.body.copy(nil)
        case "Paste": pane?.body.pasteSelecting()
        case "Undo": pane.map { undo(in: $0) }
        case "Redo": pane.map { undo(in: $0, redo: true) }

        case "New":
            guard !rest.isEmpty else {
                let new = add(Buffer(name: Names.shown(folder)), in: column)
                // The folder is a start on its name; the cursor waits at the end of it.
                window?.makeFirstResponder(new.tagView.text)
                new.tagView.text.setSelectedRange(NSRange(location: Tag.nameRange(in: new.tagView.string as NSString).upperBound, length: 0))
                return
            }
            for name in rest.split(whereSeparator: \.isWhitespace) {
                open(Names.path(String(name), in: folder), in: column, creating: true)
            }
        case "Newcol": addColumn(after: view.pane?.column ?? view.column)
        case "Del": pane.map { close($0) }
        case "Delete": pane.map { discard($0) }
        case "Delcol":
            guard let column else { return }
            let unsaved = column.panes.filter { losesText($0, closing: column.panes) }
            let saved = warnOnce(unsaved, "to close the column anyway, Delcol again")
            if warnRunning(in: column.panes, "Delcol"), saved { remove(column) }
        case "Sort": column?.sort()
        case "Zerox":
            guard let pane else { return }
            let copy = add(pane.buffer, in: pane.column)
            copy.body.select(pane.body.selectedRange())

        case "Get": pane.map { reload($0, from: rest) }
        case "Put": if let pane { save(pane, as: rest) }
        case "Putall":
            for buffer in buffers where buffer.dirty && buffer.filePath != nil {
                if let pane = buffer.panes.first { save(pane) }
            }

        case "Look":
            let wanted = rest.isEmpty ? pane?.body.selectedText ?? "" : rest
            if let pane { find(wanted, in: pane, backward: false, jumping: true) }
        case "Edit": pane.map { edit($0, rest) }
        case "Font":
            guard let buffer = pane?.buffer else { return }
            buffer.fixed.toggle()
            if buffer.isFolder { buffer.panes.first?.list() }
        case "Tab":
            guard let buffer = pane?.buffer else { return }
            if let width = Int(rest), (1...32).contains(width) { buffer.tab = width }
            else { report("Tab \(buffer.tab)\n", in: buffer.folder) }
        case "Indent":
            guard let buffer = pane?.buffer else { return }
            switch rest {
            case "on": buffer.indents = true
            case "off": buffer.indents = false
            case "ON", "OFF": for buffer in buffers { buffer.indents = rest == "ON" }
            default: report("Indent \(buffer.indents ? "on" : "off")\n", in: buffer.folder)
            }
        case "ID": pane.map { report("window id \($0.id)\n", in: $0.buffer.folder) }

        case "Kill":
            let names = rest.split(whereSeparator: \.isWhitespace).map(String.init)
            for command in running where names.isEmpty || names.contains(command.name) { command.kill() }
        case "Dump": dump(to: rest.isEmpty ? Session.dumpPath : Names.path(rest, in: folder))
        case "Load": load(from: rest.isEmpty ? Session.dumpPath : Names.path(rest, in: folder))
        case "Help": help()
        case "Words": openWords(in: column)
        case "Scripts": openScripts(in: column)
        case "Timer": timer(rest, in: folder)
        case "Alarm": alarm(rest, in: folder)
        case "Mail": mail(rest, in: folder)
        case "Share": share(rest, from: view, of: pane, in: folder)
        case "Exit": NSApp.terminate(nil)

        case "win": win(rest, from: view.pane, in: pane?.buffer.folder ?? folder, column: column)
        // Outside the shell of a win window, when it's run in one.
        case "Local": execute(rest, in: view, local: true, expanded: expanded)
        default:
            // The argument goes to a program as one word, whatever is in it.
            let quoted = argument.map { " '" + $0.replacingOccurrences(of: "'", with: "'\\''") + "'" } ?? ""
            if !local, let win = view.pane?.buffer.win, !"<|>".contains(first.prefix(1)) { return win.run(line + quoted) }
            shell(line + quoted, in: folder, pane: pane, environment: environment)
        }
    }

    /// Runs a line in the shell. With <, | or > in front, the selection in the window is
    /// replaced with its output, piped through it, or sent to it.
    private func shell(_ line: String, in folder: String, pane: PaneView?, environment extra: [String: String] = [:]) {
        var line = line, kind: Character?
        if let first = line.first, "<|>".contains(first) {
            kind = first
            line = line.dropFirst().trimmingCharacters(in: .whitespaces)
        }
        guard !line.isEmpty else { return }
        var environment = extra
        if let pane {
            environment["samfile"] = pane.buffer.path
            environment["%"] = pane.buffer.path
            environment["winid"] = String(pane.id)
        }
        let input = kind == "|" || kind == ">" ? pane?.body.selectedText ?? "" : nil
        let command = ShellCommand(line, folder: folder, environment: environment, input: input)
        let replaces = kind == "|" || kind == "<"
        let range = pane?.body.selectedRange() ?? NSRange(), version = pane?.buffer.version
        let collected = Collected(), written = Collected()
        started(command)
        Thread.detachNewThread { [weak self, weak pane] in
            // Waiting for the main thread to take each piece keeps a fast command from
            // running far ahead of the window.
            let show: @Sendable (String) -> Void = { text in
                written.add(String(text.prefix(1)))
                DispatchQueue.main.sync { MainActor.assumeIsolated { self?.report(text, in: folder) } }
            }
            var status: Int32 = 0, problem: String?
            do {
                status = try command.run(output: { replaces ? collected.add($0) : show($0) }, errors: replaces ? show : nil)
            } catch {
                problem = "\(command.name): \(error.localizedDescription)\n"
            }
            let failure = problem ?? (status == 0 ? nil : "\(command.name): exit \(status)\n")
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self else { return }
                self.finished(command)
                if let failure { self.report(failure, in: folder) }
                let shown = !written.text.isEmpty
                self.note(command, status: problem == nil ? status : nil, wrote: shown || !collected.text.isEmpty, replaced: !shown)
                guard replaces else { return }
                let output = collected.text
                // A command that failed with nothing to show shouldn't wipe out the selection.
                if failure != nil, output.isEmpty { return }
                if let pane, pane.column != nil, pane.buffer.version == version {
                    pane.buffer.undo.step { pane.body.replace(range, with: output) }
                    pane.body.select(NSRange(location: range.location, length: (output as NSString).length), scrolling: false)
                } else {
                    self.report("\(command.name): the text changed while it ran, so here is what it wrote:\n" + output, in: folder)
                }
            } }
        }
    }

    // MARK: - Edit

    /// Runs an Edit. What it prints, or what's wrong, goes to +Errors, or to `done` once it's over.
    func edit(_ pane: PaneView, _ script: String, done: (@MainActor (String, String?) -> Void)? = nil) {
        let body = pane.body, buffer = pane.buffer, folder = buffer.folder
        let text = buffer.snapshot, dot = body.selectedRange(), version = buffer.version
        let name = buffer.name, path = buffer.path, id = pane.id
        Thread.detachNewThread { [weak self, weak pane] in
            // Off the main thread: it may wait on a command, or a slow regular expression.
            let shell: Sam.Shell = { line, input in
                let command = ShellCommand(line, folder: folder, environment: ["samfile": path, "%": path, "winid": String(id)], input: input)
                let collected = Collected()
                DispatchQueue.main.sync { MainActor.assumeIsolated { self?.started(command) } }
                defer { DispatchQueue.main.async { MainActor.assumeIsolated { self?.finished(command) } } }
                let status = try command.run(output: { collected.add($0) }, errors: { text in
                    DispatchQueue.main.sync { MainActor.assumeIsolated { self?.report(text, in: folder) } }
                })
                if status != 0, collected.text.isEmpty { throw EditError("\(command.name): exit \(status)") }
                return collected.text
            }
            let outcome = Result { try Sam.run(script, on: text, dot: dot, name: name, shell: shell) }
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self, let pane, pane.column != nil else {
                    done?("", "Edit: the window was closed while it ran")
                    return
                }
                @MainActor func finish(_ output: String, _ problem: String?) {
                    if let done { return done(output, problem) }
                    self.report(output + (problem.map { $0 + "\n" } ?? ""), in: folder)
                }
                switch outcome {
                case .failure(let error):
                    finish("", "Edit: \(error)")
                case .success(let result):
                    guard buffer.version == version else {
                        return finish(result.output, result.changes.isEmpty ? nil : "Edit: the text changed while it ran, so nothing was done")
                    }
                    if let change = Sam.combined(result.changes, in: text) { buffer.undo.step { body.replace(change.range, with: change.text) } }
                    if result.undos > 0 {
                        for _ in 0..<result.undos { self.undo(in: pane) }
                    } else {
                        body.select(Sam.moved(result.dot, by: result.changes))
                    }
                    finish(result.output, nil)
                }
            } }
        }
    }

    func undo(in pane: PaneView, redo: Bool = false) {
        pane.body.breakUndoCoalescing()
        let undo = pane.buffer.undo
        if redo ? undo.canRedo : undo.canUndo { redo ? undo.redo() : undo.undo() }
        pane.buffer.refresh()
    }

    // MARK: - Button 3

    private func isListing(_ view: PaneText) -> Bool { !view.isTag && view.pane?.buffer.isFolder == true }

    /// Finds the file a name written in a window means, if there is one.
    private func resolver(for view: PaneText) -> (String) -> String? {
        let folder = view.pane?.buffer.folder ?? Names.home + "/"
        return { [weak self] name in
            guard !name.isEmpty else { return nil }
            let path = Names.path(name, in: folder)
            return FileManager.default.fileExists(atPath: path) || self?.pane(for: path) != nil ? path : nil
        }
    }

    /// Opens or finds what a range points at. `clicked` is the character clicked on, if it
    /// was a bare click rather than a sweep or a click in the selection.
    func look(_ range: NSRange, clicked: Int?, in view: PaneText, backward: Bool = false, jumping: Bool = true) {
        let resolve = resolver(for: view)
        let target = clicked != nil
            ? Plumb.target(at: clicked!, in: view.text, listing: isListing(view), resolve: resolve)?.0
            : Plumb.target(of: view.text.substring(with: range), resolve: resolve)
        guard let target else { return }
        switch target {
        case .link(let url):
            NSWorkspace.shared.open(url)
        case .file(let path, let address):
            open(path, address: address, in: view.pane?.column ?? view.column, jumping: jumping)
        case .address(let address):
            if let pane = subject(of: view) { go(to: address, in: pane, jumping: jumping) }
        case .text(let text):
            guard let pane = subject(of: view) else { return }
            // From the word itself, so the first click finds the next one.
            if view === pane.body { view.select(range, scrolling: false) }
            find(text, in: pane, backward: backward, jumping: jumping)
        }
    }

    private func find(_ text: String, in pane: PaneView, backward: Bool, jumping: Bool) {
        guard let found = Search.literal(text, in: pane.buffer.text, from: pane.body.selectedRange(), backward: backward) else { return }
        show(found, in: pane, jumping: jumping)
    }

    private func go(to address: String, in pane: PaneView, jumping: Bool) {
        do {
            let place = try Address(address).evaluate(in: pane.buffer.text, dot: pane.body.selectedRange())
            show(place, in: pane, jumping: jumping)
        } catch {
            report("\(error)\n", in: pane.buffer.folder)
        }
    }

    /// Selects a place in a window and, if the mouse asked for it, puts the pointer there,
    /// so another click carries on from it.
    private func show(_ range: NSRange, in pane: PaneView, jumping: Bool) {
        pane.column?.show(pane)
        pane.body.select(range)
        guard jumping, Settings.pointerJumps, let window, let screen = NSScreen.screens.first,
              let event = NSApp.currentEvent, [.leftMouseUp, .rightMouseUp, .otherMouseUp].contains(event.type) else { return }
        let rect = pane.body.rect(of: range)
        let inWindow = pane.body.convert(NSPoint(x: rect.minX + 4, y: rect.midY), to: nil)
        let onScreen = window.convertPoint(toScreen: inWindow)
        // Quartz measures down from the top of the first screen.
        CGWarpMouseCursorPosition(CGPoint(x: onScreen.x, y: screen.frame.maxY - onScreen.y))
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    // MARK: - Files

    /// Shows a file or folder, in its window if it has one already.
    func open(_ path: String, address: String? = nil, in column: ColumnView? = nil, creating: Bool = false, jumping: Bool = true) {
        if let pane = pane(for: path) {
            if let address { go(to: address, in: pane, jumping: jumping) } else { show(pane.body.selectedRange(), in: pane, jumping: jumping) }
            window?.makeFirstResponder(pane.body)
            return
        }
        let folder = Names.folder(of: path)
        guard let buffer = read(path, reportingTo: folder, creating: creating) else { return }
        let pane = add(buffer, in: column)
        window?.makeFirstResponder(pane.body)
        if let address { go(to: address, in: pane, jumping: jumping) } else { show(NSRange(), in: pane, jumping: jumping) }
    }

    /// Reads a file or folder into a new buffer. A picture or the like is handed to the
    /// app for it instead, and nil comes back.
    func read(_ path: String, reportingTo folder: String, creating: Bool = false) -> Buffer? {
        do {
            if Folder.isFolder(path) {
                let buffer = Buffer(name: Names.shown(path.hasSuffix("/") ? path : path + "/"))
                buffer.listing = try Folder.names(in: path)
                return buffer
            }
            let buffer = Buffer(name: Names.shown(path))
            if creating, !FileManager.default.fileExists(atPath: path) { return buffer }
            buffer.load(try FileText(path: path), from: path)
            return buffer
        } catch FileText.Problem.binary {
            openElsewhere(path, reportingTo: folder)
        } catch FileText.Problem.tooBig {
            report("\(Names.shown(path)): too big to edit, over \(FileText.largest >> 20) MB\n", in: folder)
        } catch {
            report("\(Names.shown(path)): \(error.localizedDescription)\n", in: folder)
            if (error as? CocoaError)?.code == .fileReadNoPermission {
                report("If the file is yours, allow Tagline in System Settings, Privacy & Security, Files & Folders.\n", in: folder)
            }
        }
        return nil
    }

    /// Pictures, sound, film and PDFs open in their own app. Anything else that isn't text
    /// is left alone, since opening it might run it.
    private func openElsewhere(_ path: String, reportingTo folder: String) {
        let url = URL(fileURLWithPath: path)
        let type = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType
        if let type, [.image, .audiovisualContent, .pdf].contains(where: { type.conforms(to: $0) }) {
            NSWorkspace.shared.open(url)
        } else {
            report("\(Names.shown(path)): not a text file\n", in: folder)
        }
    }

    private func reload(_ pane: PaneView, from other: String) {
        let buffer = pane.buffer
        let path = other.isEmpty ? buffer.path : Names.path(other, in: buffer.folder)
        guard !path.isEmpty else { return report("Get: no file name\n", in: buffer.folder) }
        do {
            if Folder.isFolder(path) {
                buffer.listing = try Folder.names(in: path)
                pane.list()
                return
            }
            if buffer.dirty, !warnOnce([pane], "to lose the changes, Get again") { return }
            let place = pane.body.selectedRange()
            let file = try FileText(path: path)
            if other.isEmpty { buffer.load(file, from: path, keepingUndoIn: pane) }
            else { pane.body.replace(NSRange(location: 0, length: buffer.storage.length), with: file.text) }
            pane.body.select(NSRange(location: min(place.location, buffer.storage.length), length: 0))
        } catch {
            report("\(Names.shown(path)): \(error is FileText.Problem ? "not a text file" : error.localizedDescription)\n", in: buffer.folder)
        }
    }

    /// Writes a window to its file, or a copy to another. Says so first, once, if that
    /// would write over something this window never read.
    @discardableResult
    func save(_ pane: PaneView, as other: String = "") -> Bool {
        let buffer = pane.buffer, folder = buffer.folder
        let path = other.isEmpty ? buffer.path : Names.path(other, in: folder)
        func refuse(_ why: String) -> Bool {
            report(why + "\n", in: folder)
            return false
        }
        if path.isEmpty { return refuse("Put: no file name; write one at the start of the tag") }
        if path.hasSuffix("/") || Folder.isFolder(path) { return refuse("\(Names.shown(path)): is a folder") }
        if other.isEmpty, buffer.isOutput { return refuse("Put: \(buffer.name) isn't a file; give Put a name to write it to one") }
        if let disk = FileText.modified(path) {
            let known = buffer.filePath == path
            if !known || disk != buffer.file.modified {
                let warning = "put \(path) \(disk.timeIntervalSince1970)"
                if buffer.warned != warning {
                    buffer.warned = warning
                    return refuse("\(Names.shown(path)): \(known ? "changed on disk since it was read" : "already exists"); to write over it, Put again")
                }
            }
        }
        var file = buffer.file
        file.text = buffer.snapshot as String
        do { try file.write(to: path) } catch { return refuse("\(Names.shown(path)): \(error.localizedDescription)") }
        Scripts.allow(path, text: file.text)
        if path == buffer.path { buffer.markSaved(file, at: path) }
        return true
    }

    // MARK: - Closing

    /// Whether closing a window loses text, its copies among `closing` going too.
    private func losesText(_ pane: PaneView, closing: [PaneView]) -> Bool {
        pane.buffer.dirty && pane.buffer.panes.allSatisfy { copy in closing.contains { $0 === copy } }
    }

    /// Whether to go ahead: yes if nothing has changes, or it was already asked.
    private func warnOnce(_ panes: [PaneView], _ advice: String) -> Bool {
        let fresh = panes.filter { $0.buffer.warned != "\(advice) \($0.buffer.version)" }
        for pane in fresh {
            pane.buffer.warned = "\(advice) \(pane.buffer.version)"
            report("\(pane.buffer.name.isEmpty ? "unnamed window" : pane.buffer.name): has changes that aren't saved; \(advice)\n",
                   in: pane.buffer.folder)
        }
        return fresh.isEmpty
    }

    /// Whether to go ahead with closing windows whose shells may be in the middle of something.
    private func warnRunning(in closing: [PaneView], _ word: String) -> Bool {
        var fresh = false
        for pane in closing where pane.buffer.panes.allSatisfy({ copy in closing.contains { $0 === copy } }) {
            let buffer = pane.buffer
            guard let program = buffer.win?.terminal.busyWith, buffer.warned != "running \(program)" else { continue }
            buffer.warned = "running \(program)"
            fresh = true
            report("\(buffer.name): \(program) is still running; to stop it and close the window, \(word) again\n", in: buffer.folder)
        }
        return !fresh
    }

    func close(_ pane: PaneView) {
        if losesText(pane, closing: [pane]), !warnOnce([pane], "to close it anyway, Del again") { return }
        guard warnRunning(in: [pane], "Del") else { return }
        discard(pane)
    }

    func help() {
        if let pane = pane(for: Names.home + "/+Help") {
            // One kept from an older version may say something else. You may have written in
            // it too, so Undo brings back what was there.
            if !pane.buffer.text.isEqual(to: Guide.text) {
                pane.body.replace(NSRange(location: 0, length: pane.buffer.storage.length), with: Guide.text)
            }
            return show(NSRange(), in: pane, jumping: false)
        }
        let buffer = Buffer(name: Names.shown(Names.home + "/+Help"))
        buffer.fixed = false
        buffer.fill(Guide.text)
        add(buffer, in: columns.first)
    }
}

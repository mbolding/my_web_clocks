// The model — one editor window's tag line, and what its clicks run and open. Prompt and
// Pointing work out what's meant; this does it. Nothing runs but what you click or press
// Return on.

import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
final class EditorModel: ObservableObject {
    /// The tag line's text, kept with the file.
    @Published var tag = Reopening.standardTag
    @Published private(set) var output = ""
    @Published private(set) var running: ShellCommand?

    /// The window's number, which scripts know it by.
    let id: Int
    private static var lastID = 0
    /// The path a script gave a window that has no file, such as +todo in a project's folder.
    var scriptName: String?

    weak var text: EditorTextView?
    weak var tagView: TagTextView?
    var file: URL?
    var openDocument: ((URL) async throws -> Void)?
    /// Goes up with every change to the text, to tell if it changed while a command ran.
    var version = 0

    /// Where to go in a file once its window opens.
    private struct Jump { var heading: String?, address: String? }
    private static var jumps: [String: Jump] = [:]
    private static let all = NSHashTable<EditorModel>.weakObjects()

    private var quitting: NSObjectProtocol?

    init() {
        Self.lastID += 1
        id = Self.lastID
        Self.all.add(self)
        quitting = NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.keepPlace()
                self?.stop()
            }
        }
    }

    deinit {
        if let quitting { NotificationCenter.default.removeObserver(quitting) }
    }

    /// The folder commands run in and file names start from.
    private var folder: String {
        if file == nil, let scriptName { return Names.folder(of: scriptName) }
        return (file?.deletingLastPathComponent().path ?? Names.home) + "/"
    }

    // MARK: - Running

    /// Puts the cursor at the end of the tag line, showing it if it's hidden.
    func focusTag() {
        UserDefaults.standard.set(true, forKey: TagLine.shownKey)
        // It may only be on its way into the window.
        DispatchQueue.main.async { [weak self] in
            guard let view = self?.tagView else { return }
            view.window?.makeFirstResponder(view)
            view.setSelectedRange(NSRange(location: (view.string as NSString).length, length: 0))
        }
    }

    func focusText() { text?.window?.makeFirstResponder(text) }

    func clearOutput() { output = "" }

    /// Runs the command in code at a click, or the selection if the click is in it. False,
    /// having done nothing, anywhere else, so a stray click in prose is harmless.
    @discardableResult
    func runCommand(at index: Int, onText: Bool, selection: NSRange) -> Bool {
        guard let text else { return false }
        if onText, NSLocationInRange(index, selection) {
            run((text.string as NSString).substring(with: selection), isSelection: true)
            return true
        }
        guard let command = Pointing.command(at: index, onText: onText, in: text.string) else { return false }
        run(command)
        return true
    }

    /// The same from the keyboard.
    func runAtCursor() {
        guard let text else { return }
        let range = text.selectedRange()
        if !runCommand(at: range.location, onText: true, selection: range) {
            output = ""
            say("Select a command, or put the cursor in one written as code")
        }
    }

    /// Runs some text. `isSelection` says it's the selection itself, so there's no other
    /// text selected for it to work on.
    func run(_ typed: String, isSelection: Bool = false) {
        guard let text else { return }
        let selected = isSelection ? "" : (text.string as NSString).substring(with: text.selectedRange())
        let words = Words((try? String(contentsOfFile: Words.path, encoding: .utf8)) ?? "")
        guard let request = Prompt.read(typed, selected: selected, words: words) else { return }
        if let running { return say("\(running.name) is still running; Command-. stops it") }
        output = ""
        switch request {
        case .edit(let script): edit(script)
        case .go(let address): go(to: address)
        case .answer(let answer): say(answer)
        case .link(let url): openElsewhere(url)
        case .shell(let command, let pipe, let environment): shell(command, pipe: pipe, environment: environment)
        case .command(let name, let rest): builtIn(name, rest)
        case .problem(let problem): say(problem)
        }
    }

    func builtIn(_ name: String, _ rest: String) {
        guard let text else { return }
        switch name {
        case "Undo": if text.undoManager?.canUndo == true { text.undoManager?.undo() } else { say("Nothing to undo") }
        case "Redo": if text.undoManager?.canRedo == true { text.undoManager?.redo() } else { say("Nothing to redo") }
        // With nothing selected these would empty the clipboard.
        case "Cut": if text.selectedRange().length > 0 { text.cut(nil) }
        case "Snarf", "Copy": if text.selectedRange().length > 0 { text.copy(nil) }
        case "Paste": text.pasteAsPlainText(nil)
        case "Look": find(rest.isEmpty ? (text.string as NSString).substring(with: text.selectedRange()) : rest)
        case "Words": openWords()
        case "Scripts": openScripts(rest)
        case "Help": Help.open()
        case "New": NSDocumentController.shared.newDocument(nil)
        // Through the window's own document, so Save asks for a name when there isn't one,
        // and closing asks about changes.
        case "Put": text.window.flatMap { NSDocumentController.shared.document(for: $0) }?.save(nil)
        case "Del": text.window?.performClose(nil)
        default: break
        }
    }

    private func find(_ wanted: String, backward: Bool = false) {
        guard let text else { return }
        if wanted.isEmpty { return say("Select some text to look for, or put it after Look") }
        let ns = text.string as NSString
        guard let found = Search.literal(wanted, in: ns, from: text.selectedRange(), backward: backward) else {
            return say("\(wanted) isn't here")
        }
        text.reveal(found)
        text.showFindIndicator(for: found)
    }

    func stop() { running?.kill() }

    /// Puts what was written into the text, over the selection.
    func insertOutput() {
        guard let text else { return }
        let range = text.selectedRange(), new = output.trimmingCharacters(in: .newlines)
        text.replace(range, with: new)
        text.reveal(NSRange(location: range.location, length: (new as NSString).length))
        text.window?.makeFirstResponder(text)
    }

    private func say(_ message: String) {
        if !output.isEmpty, !output.hasSuffix("\n") { output += "\n" }
        output += message
    }

    private func go(to address: String) {
        guard let text else { return }
        do {
            text.reveal(try Address(address).evaluate(in: text.string as NSString, dot: text.selectedRange()))
            text.window?.makeFirstResponder(text)
        } catch { say("\(error)") }
    }

    private var environment: [String: String] {
        let path = file?.path ?? ""
        return ["samfile": path, "%": path, "winid": String(id)]
    }

    private func shell(_ line: String, pipe: Character?, environment extra: [String: String]) {
        guard let text else { return }
        let range = text.selectedRange(), version = version
        let input = pipe == "|" || pipe == ">" ? (text.string as NSString).substring(with: range) : nil
        let command = ShellCommand(line, folder: folder, environment: environment.merging(extra) { $1 }, input: input)
        let replaces = pipe == "|" || pipe == "<"
        let collected = Collected()
        running = command
        Thread.detachNewThread { [weak self] in
            // Waiting for the main thread keeps a fast command from running far ahead.
            let show: @Sendable (String) -> Void = { piece in
                DispatchQueue.main.sync { MainActor.assumeIsolated { self?.output += piece } }
            }
            var status: Int32 = 0, problem: String?
            do {
                status = try command.run(output: { replaces ? collected.add($0) : show($0) }, errors: replaces ? show : nil)
            } catch { problem = "\(command.name): \(error.localizedDescription)" }
            let failure = problem ?? (status == 0 ? nil : "\(command.name): exit \(status)")
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self else { return }
                self.running = nil
                if let failure { self.say(failure) }
                guard replaces, let text = self.text else { return }
                // A command that failed shouldn't wipe out the text it was given.
                if failure != nil { return collected.text.isEmpty ? () : self.say(collected.text) }
                guard self.version == version else {
                    return self.say("The text changed while \(command.name) ran, so here is what it wrote:\n" + collected.text)
                }
                text.step { text.replace(range, with: collected.text) }
                text.reveal(NSRange(location: range.location, length: (collected.text as NSString).length))
            } }
        }
    }

    /// Runs an Edit. What it prints, or what's wrong, goes under the tag line, or to `done` once it's over.
    func edit(_ script: String, done: (@MainActor (String, String?) -> Void)? = nil) {
        guard let text else { done?("", "Edit: the window is closed"); return }
        // The view's own string goes on changing as you type, so the Edit needs a copy.
        let whole = (text.string as NSString).copy() as! NSString, dot = text.selectedRange(), version = version
        let folder = folder, environment = environment, name = file?.lastPathComponent ?? ""
        // Off the main thread: it may wait on a command, or a slow regular expression.
        Thread.detachNewThread { [weak self] in
            let shell: Sam.Shell = { line, input in
                let command = ShellCommand(line, folder: folder, environment: environment, input: input)
                let collected = Collected()
                // The script that asked for this Edit, if one did, is running too.
                let outer = DispatchQueue.main.sync { MainActor.assumeIsolated {
                    let outer = self?.running
                    self?.running = command
                    return outer
                } }
                defer { DispatchQueue.main.async { MainActor.assumeIsolated {
                    if self?.running === command { self?.running = outer }
                } } }
                let status = try command.run(output: { collected.add($0) }, errors: { piece in
                    DispatchQueue.main.sync { MainActor.assumeIsolated { self?.output += piece } }
                })
                // Any failure leaves the whole Edit undone.
                if status != 0 { throw EditError("\(command.name): exit \(status), so nothing was changed") }
                return collected.text
            }
            let outcome = Result { try Sam.run(script, on: whole, dot: dot, name: name, shell: shell) }
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self, let text = self.text else {
                    done?("", "Edit: the window was closed while it ran")
                    return
                }
                @MainActor func finish(_ output: String, _ problem: String?) {
                    if let done { return done(output, problem) }
                    if !output.isEmpty { self.say(output) }
                    if let problem { self.say(problem) }
                }
                switch outcome {
                case .failure(let error): finish("", "\(error)")
                case .success(let result):
                    guard self.version == version else {
                        return finish(result.output, result.changes.isEmpty ? nil : "The text changed while it ran, so nothing was done")
                    }
                    if let change = Sam.combined(result.changes, in: whole) { text.step { text.replace(change.range, with: change.text) } }
                    if result.undos > 0 {
                        for _ in 0..<result.undos where text.undoManager?.canUndo == true { text.undoManager?.undo() }
                    } else {
                        text.reveal(Sam.moved(result.dot, by: result.changes))
                    }
                    finish(result.output, nil)
                }
            } }
        }
    }

    private func openWords() {
        do { try Self.openWords() } catch { say("Words: \(error.localizedDescription)") }
    }

    /// Opens the file your words are in, which Tagline uses too.
    static func openWords() throws {
        let url = URL(fileURLWithPath: Words.path)
        let kept = try? String(contentsOf: url, encoding: .utf8)
        if kept?.allSatisfy(\.isWhitespace) ?? !FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Words.standard.write(to: url, atomically: true, encoding: .utf8)
        }
        try openPlain(url)
    }

    /// Whether a file is your words or one of your scripts: text, though its name doesn't say so.
    static func isPlain(_ url: URL) -> Bool {
        let path = url.resolvingSymlinksInPath().path
        func real(_ path: String) -> String { URL(fileURLWithPath: path).resolvingSymlinksInPath().path }
        return path == real(Words.path) || path.hasPrefix(real(Scripts.folder) + "/") && !path.hasSuffix(".md")
    }

    /// Opens the page about your scripts, which Tagline runs too, or one of them, making it if it's new.
    private func openScripts(_ name: String) {
        do {
            try Scripts.prepare()
            if name.isEmpty {
                let page = URL(fileURLWithPath: Scripts.readme).resolvingSymlinksInPath()
                // One that's open already may be from before.
                if let text = try? String(contentsOf: page, encoding: .utf8), Self.refresh(page, with: text) { return }
                return open(page, Jump())
            }
            guard !name.contains("/"), !name.contains(where: \.isWhitespace) else { return say("Scripts: \(name) can't be a script's name") }
            let path = Scripts.folder + "/" + name
            if !FileManager.default.fileExists(atPath: path) { try Scripts.write("#!/bin/sh\n", to: path) }
            try Self.openPlain(URL(fileURLWithPath: path))
        } catch { say("Scripts: \(error.localizedDescription)") }
    }

    static func openPlain(_ url: URL) throws {
        if let window = showing(url.resolvingSymlinksInPath())?.text?.window { return window.makeKeyAndOrderFront(nil) }
        // Its name has no extension to say it's text, so opening it the usual way would fail.
        let documents = NSDocumentController.shared
        let document = try documents.document(for: url) ?? documents.makeDocument(withContentsOf: url, ofType: UTType.plainText.identifier)
        if document.windowControllers.isEmpty {
            documents.addDocument(document)
            document.makeWindowControllers()
        }
        document.showWindows()
    }

    // MARK: - Clicks

    /// Button 3 in the text: opens what's there, or finds the next place the text appears.
    /// `swept` is text dragged over, or the selection clicked in.
    func look(at index: Int, swept: NSRange?, backward: Bool = false) {
        guard let text else { return }
        let ns = text.string as NSString
        output = ""
        if let swept { return look(for: ns.substring(with: swept), backward: backward) }
        if follow(at: index) { return }
        guard let word = Plumb.word(at: index, in: ns) else { return }
        // From the word itself, so the first click finds the next one.
        text.setSelectedRange(word)
        find(ns.substring(with: word), backward: backward)
    }

    /// The same for text from the tag line, or that was swept.
    func look(for wanted: String, backward: Bool = false) {
        switch Plumb.target(of: wanted, resolve: resolver) {
        case .link(let url)?: openElsewhere(url)
        case .file(let path, let address)?: open(URL(fileURLWithPath: path), Jump(heading: nil, address: address))
        case .address(let address)?: go(to: address)
        case .text(let wanted)?: find(wanted, backward: backward)
        case nil: break
        }
    }

    /// Finds the file a name means, starting from the document's folder.
    private var resolver: (String) -> String? {
        let folder = folder
        return { name in
            let path = Names.path(name, in: folder)
            return FileManager.default.fileExists(atPath: path) ? path : nil
        }
    }

    /// Opens what's at a click; false if there's no link or file there.
    func follow(at index: Int) -> Bool {
        guard let text else { return false }
        let spot = Pointing.target(at: index, in: text.string, resolve: resolver)
        switch spot {
        case nil: return false
        case .link(let url)?: openElsewhere(url)
        case .place(let range)?: text.reveal(range)
        case .missing(let message)?:
            output = ""
            say(message)
        case .newNote(let name)?: makeNote(name)
        case .file(let path, let heading, let address)?: open(URL(fileURLWithPath: path), Jump(heading: heading, address: address))
        }
        return true
    }

    /// Makes an empty note, and the folder it's in, and opens it.
    private func makeNote(_ name: String) {
        guard file != nil else { return say("Save this document first, so there's a folder to make \(name) in") }
        let url = URL(fileURLWithPath: Names.path(name, in: folder))
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data().write(to: url, options: .withoutOverwriting)
        } catch { return say("\(name): \(error.localizedDescription)") }
        open(url, Jump())
    }

    private func openElsewhere(_ url: URL) {
        if !NSWorkspace.shared.open(url) { say("Nothing opens \(url.absoluteString)") }
    }

    /// Text opens here, and folders, pictures, sound, film and PDFs in their own apps. Anything
    /// else is only shown in Finder, since opening it might run it.
    private func open(_ url: URL, _ jump: Jump) {
        // Through any links, or one to a program would pass for something else.
        let url = url.resolvingSymlinksInPath()
        if Self.isPlain(url), !Folder.isFolder(url.path) {
            do { try Self.openPlain(url) } catch { say("\(url.lastPathComponent): \(error.localizedDescription)") }
            return
        }
        guard let type = try? url.resourceValues(forKeys: [.contentTypeKey]).contentType else { return say("Can't read \(url.path)") }
        if type.conforms(to: .markdown) || type.conforms(to: .plainText) {
            if let model = Self.showing(url) {
                model.text?.window?.makeKeyAndOrderFront(nil)
                return model.jump(jump)
            }
            Self.jumps[url.path] = jump
            Task {
                do { try await openDocument?(url) } catch {
                    Self.jumps[url.path] = nil
                    say("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
        } else if [UTType.folder, .image, .audiovisualContent, .pdf].contains(where: { type.conforms(to: $0) }) {
            openElsewhere(url)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    /// The window's document. A closed window can outlive its own, and what's typed there
    /// couldn't be saved.
    var nsDocument: NSDocument? { text?.window.flatMap { NSDocumentController.shared.document(for: $0) } }

    /// Every open window, oldest first.
    static var open: [EditorModel] { all.allObjects.filter { $0.nsDocument != nil }.sorted { $0.id < $1.id } }

    static func showing(_ url: URL) -> EditorModel? { open.first { $0.file?.resolvingSymlinksInPath() == url } }

    /// Puts the guide back as it was in a window that has it open. Undo brings back changes.
    static func refresh(_ url: URL, with new: String) -> Bool {
        guard let text = showing(url)?.text else { return false }
        if text.string != new { text.replace(NSRange(location: 0, length: (text.string as NSString).length), with: new) }
        text.reveal(NSRange())
        text.window?.makeKeyAndOrderFront(nil)
        return true
    }

    private func jump(_ jump: Jump) {
        guard let text else { return }
        if let heading = jump.heading {
            guard let range = Pointing.heading(heading, in: text.string) else { return say("There's no heading for #\(heading)") }
            text.reveal(range)
        } else if let address = jump.address { go(to: address) }
    }

    // MARK: - Places

    /// Brings back the file's tag line, and goes where a link into the file led, or else where you left off in it. Called as the
    /// text arrives, so it waits for the window to be laid out before scrolling.
    func settle() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let text = self.text else { return }
            guard let file = self.file else { return self.takeScriptName() }
            if let tag = Reopening.tag(for: file) { self.tag = tag }
            if let jump = Self.jumps.removeValue(forKey: file.resolvingSymlinksInPath().path), jump.heading ?? jump.address != nil {
                return self.jump(jump)
            }
            guard let place = Reopening.place(in: file) else { return }
            let length = (text.string as NSString).length
            let start = min(max(0, place.location), length)
            text.reveal(NSRange(location: start, length: min(max(0, place.length), length - start)))
        }
    }

    func keepPlace() {
        guard let text, let file else { return }
        Reopening.keep(text.selectedRange(), tag: tag, in: file)
    }
}

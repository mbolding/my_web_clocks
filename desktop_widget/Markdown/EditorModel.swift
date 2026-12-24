// The model — one editor window's command line, and what its clicks open. Prompt and
// Pointing work out what's meant; this does it. Nothing runs but a line you press Return on.

import SwiftUI
import AppKit
import UniformTypeIdentifiers

@MainActor
final class EditorModel: ObservableObject {
    @Published private(set) var isShown = false
    @Published var line = ""
    @Published private(set) var output = ""
    @Published private(set) var running: ShellCommand?

    weak var text: EditorTextView?
    weak var field: NSTextField?
    var file: URL?
    var openDocument: ((URL) async throws -> Void)?
    /// Goes up with every change to the text, to tell if it changed while a command ran.
    var version = 0

    /// Where to go in a file once its window opens.
    private struct Jump { var heading: String?, address: String? }
    private static var jumps: [String: Jump] = [:]
    private static let all = NSHashTable<EditorModel>.weakObjects()

    /// Lines run in any window, for the up arrow.
    private static var history: [String] = []
    private var recalled: Int?

    private var quitting: NSObjectProtocol?

    init() {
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
    private var folder: String { (file?.deletingLastPathComponent().path ?? Names.home) + "/" }

    // MARK: - The command line

    func show() {
        isShown = true
        recalled = nil
        focusField()
    }

    func hide() {
        isShown = false
        output = ""
        text?.window?.makeFirstResponder(text)
    }

    func clearOutput() { output = "" }

    private func focusField() {
        // The bar may only be on its way into the window.
        DispatchQueue.main.async { [weak self] in
            guard let field = self?.field else { return }
            field.window?.makeFirstResponder(field)
        }
    }

    /// Up (-1) and down (1) through the lines run before.
    func recall(_ step: Int) {
        let next = (recalled ?? Self.history.count) + step
        guard next >= 0, next <= Self.history.count else { return }
        recalled = next
        line = next == Self.history.count ? "" : Self.history[next]
    }

    func run() {
        guard let text, running == nil else { return }
        let typed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let selected = (text.string as NSString).substring(with: text.selectedRange())
        let words = Words((try? String(contentsOfFile: Words.path, encoding: .utf8)) ?? "")
        guard let request = Prompt.read(typed, selected: selected, words: words) else { return }
        if Self.history.last != typed { Self.history.append(typed) }
        recalled = nil
        output = ""
        switch request {
        case .edit(let script): edit(script)
        case .go(let address): go(to: address)
        case .answer(let answer): say(answer)
        case .link(let url): openElsewhere(url)
        case .shell(let command, let pipe, let environment): shell(command, pipe: pipe, environment: environment)
        case .words: openWords()
        case .problem(let problem): say(problem)
        }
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
        isShown = true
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
        return ["samfile": path, "%": path]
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
                text.replace(range, with: collected.text)
                text.reveal(NSRange(location: range.location, length: (collected.text as NSString).length))
            } }
        }
    }

    private func edit(_ script: String) {
        guard let text else { return }
        let whole = text.string as NSString, dot = text.selectedRange(), version = version
        let folder = folder, environment = environment, name = file?.lastPathComponent ?? ""
        // Off the main thread: it may wait on a command, or a slow regular expression.
        Thread.detachNewThread { [weak self] in
            let shell: Sam.Shell = { line, input in
                let command = ShellCommand(line, folder: folder, environment: environment, input: input)
                let collected = Collected()
                DispatchQueue.main.sync { MainActor.assumeIsolated { self?.running = command } }
                defer { DispatchQueue.main.async { MainActor.assumeIsolated { self?.running = nil } } }
                let status = try command.run(output: { collected.add($0) }, errors: { piece in
                    DispatchQueue.main.sync { MainActor.assumeIsolated { self?.output += piece } }
                })
                // Any failure leaves the whole Edit undone.
                if status != 0 { throw EditError("\(command.name): exit \(status), so nothing was changed") }
                return collected.text
            }
            let outcome = Result { try Sam.run(script, on: whole, dot: dot, name: name, shell: shell) }
            DispatchQueue.main.async { MainActor.assumeIsolated {
                guard let self, let text = self.text else { return }
                switch outcome {
                case .failure(let error): self.say("\(error)")
                case .success(let result):
                    if !result.output.isEmpty { self.say(result.output) }
                    guard self.version == version else {
                        if !result.changes.isEmpty { self.say("The text changed while it ran, so nothing was done") }
                        return
                    }
                    if let change = Sam.combined(result.changes, in: whole) { text.replace(change.range, with: change.text) }
                    if result.undos > 0 {
                        for _ in 0..<result.undos where text.undoManager?.canUndo == true { text.undoManager?.undo() }
                    } else {
                        text.reveal(Sam.moved(result.dot, by: result.changes))
                    }
                }
            } }
        }
    }

    /// Your words are Tagline's, so they open there if it's installed.
    private func openWords() {
        let url = URL(fileURLWithPath: Words.path)
        do {
            let kept = try? String(contentsOf: url, encoding: .utf8)
            if kept?.allSatisfy(\.isWhitespace) ?? !FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Words.standard.write(to: url, atomically: true, encoding: .utf8)
            }
        } catch { return say("Words: \(error.localizedDescription)") }
        let apps = ["com.mbolding.tagline", "com.apple.TextEdit"]
        guard let app = apps.lazy.compactMap({ NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }).first else { return }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }

    // MARK: - Clicks

    /// Puts the command at a click on the command line, for Return to run. Does nothing in prose.
    func offerCommand(at index: Int, onText: Bool) {
        guard let text, let command = Pointing.command(at: index, onText: onText, in: text.string) else { return }
        line = command
        output = ""
        show()
    }

    /// Opens what's at a click; false if there's no link or file there.
    func follow(at index: Int) -> Bool {
        guard let text else { return false }
        let folder = folder
        let spot = Pointing.target(at: index, in: text.string) { name in
            let path = Names.path(name, in: folder)
            return FileManager.default.fileExists(atPath: path) ? path : nil
        }
        switch spot {
        case nil: return false
        case .link(let url)?: openElsewhere(url)
        case .place(let range)?: text.reveal(range)
        case .missing(let message)?:
            output = ""
            say(message)
        case .file(let path, let heading, let address)?: open(URL(fileURLWithPath: path), Jump(heading: heading, address: address))
        }
        return true
    }

    private func openElsewhere(_ url: URL) {
        if !NSWorkspace.shared.open(url) { say("Nothing opens \(url.absoluteString)") }
    }

    /// Text opens here, and folders, pictures, sound, film and PDFs in their own apps. Anything
    /// else is only shown in Finder, since opening it might run it.
    private func open(_ url: URL, _ jump: Jump) {
        // Through any links, or one to a program would pass for something else.
        let url = url.resolvingSymlinksInPath()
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

    private static func showing(_ url: URL) -> EditorModel? {
        all.allObjects.first { $0.text?.window != nil && $0.file?.resolvingSymlinksInPath() == url }
    }

    private func jump(_ jump: Jump) {
        guard let text else { return }
        if let heading = jump.heading {
            guard let range = Pointing.heading(heading, in: text.string) else { return say("There's no heading for #\(heading)") }
            text.reveal(range)
        } else if let address = jump.address { go(to: address) }
    }

    // MARK: - Places

    /// Goes where a link into the file led, or else where you left off in it. Called as the
    /// text arrives, so it waits for the window to be laid out before scrolling.
    func settle() {
        DispatchQueue.main.async { [weak self] in
            guard let self, let text = self.text, let file = self.file else { return }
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
        Reopening.keep(text.selectedRange(), in: file)
    }
}

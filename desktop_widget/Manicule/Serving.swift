// Serving — the app's side of the tagline command, which works Manicule's documents for the
// scripts it runs just as it does Tagline's windows for Tagline's.

import AppKit
import UniformTypeIdentifiers

extension EditorModel {
    /// Names scripts have asked for, for new windows still on their way.
    private static var expected: [String] = []

    static func startServing() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Manicule").path
        do {
            try Remote.start(in: support) { request, reply in
                DispatchQueue.main.async { MainActor.assumeIsolated { answer(request, reply) } }
            }
        } catch {
            NSLog("Scripts can't work Manicule's documents: %@", (error as? Remote.Problem)?.description ?? error.localizedDescription)
        }
    }

    /// Takes the name a script gave the new window this is, if one did.
    func takeScriptName() {
        guard scriptName == nil, !Self.expected.isEmpty else { return }
        scriptName = Self.expected.removeFirst()
    }

    /// Shows the name a script gave it, once it's in its window. SwiftUI titles a window
    /// without a file itself.
    private func showScriptName() {
        guard file == nil, let scriptName else { return }
        let name = (scriptName as NSString).lastPathComponent
        nsDocument?.displayName = name
        text?.window?.title = name
    }

    private static func answer(_ request: Remote.Request, _ reply: @escaping @Sendable (Remote.Reply) -> Void) {
        func refuse(_ why: String) { reply(Remote.Reply(problem: why)) }
        switch request.verb {
        case .list:
            let lines = open.map { "\($0.id)\t\($0.path)\($0.nsDocument?.isDocumentEdited == true ? "\tchanged" : "")\n" }
            return reply(Remote.Reply(output: lines.joined()))
        case .open:
            return show(request.words) { model, problem in
                reply(model.map { Remote.Reply(output: "\($0.id)\n") } ?? Remote.Reply(problem: problem))
            }
        default: break
        }

        guard let id = request.window else { return refuse("which window? Give its number, from tagline list") }
        guard let model = open.first(where: { $0.id == id }), let text = model.text else { return refuse("there's no window \(id)") }
        let end = (text.string as NSString).length
        switch request.verb {
        case .read:
            reply(Remote.Reply(output: text.string))
        case .write, .add:
            let whole = request.verb == .write
            text.step { text.replace(NSRange(location: whole ? 0 : end, length: whole ? end : 0), with: request.text ?? "") }
            if whole { text.setSelectedRange(NSRange()) }
            model.settleOutput()
            reply(Remote.Reply())
        case .run:
            let name = String(request.words.prefix { !$0.isWhitespace })
            let rest = request.words.dropFirst(name.count).trimmingCharacters(in: .whitespaces)
            // Edit takes a while, and what it prints is for the script.
            if name == "Edit" {
                return model.edit(rest) { output, problem in
                    model.settleOutput()
                    reply(Remote.Reply(output: output, problem: problem))
                }
            }
            guard Prompt.commands.contains(name) else {
                return refuse("\(name) isn't one of Manicule's commands; a script can run it itself")
            }
            // Only where there's something to do: a step with nothing in it would still take an Undo.
            let changes = name == "Cut" && text.selectedRange().length > 0
                || name == "Paste" && NSPasteboard.general.string(forType: .string)?.isEmpty == false
            if changes { text.step { model.builtIn(name, rest) } } else { model.builtIn(name, rest) }
            reply(Remote.Reply())
        case .list, .open: break
        }
    }

    private var path: String { file?.path ?? scriptName ?? "" }

    /// A window for a script's results, named +todo or the like, isn't a file to save, so
    /// closing it shouldn't ask.
    private func settleOutput() {
        if file == nil, let scriptName, Names.isOutput(scriptName) { nsDocument?.updateChangeCount(.changeCleared) }
    }

    /// Finds the window for a path, or opens a file, or a new window with that name.
    private static func show(_ path: String, _ done: @escaping @MainActor (EditorModel?, String?) -> Void) {
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        func find() -> EditorModel? { showing(url) ?? open.first { $0.file == nil && $0.scriptName == path } }
        // Without taking the keyboard, since you may be typing somewhere else by now.
        if let model = find() {
            model.text?.window?.orderFront(nil)
            return done(model, nil)
        }
        func wait(_ tries: Int) {
            if let model = find() {
                model.showScriptName()
                return done(model, nil)
            }
            guard tries > 0 else {
                expected.removeAll { $0 == path }
                return done(nil, "\(path): its window didn't open")
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { MainActor.assumeIsolated { wait(tries - 1) } }
        }
        guard FileManager.default.fileExists(atPath: url.path) else {
            expected.append(path)
            NSDocumentController.shared.newDocument(nil)
            return wait(100)
        }
        if Folder.isFolder(url.path) { return done(nil, "\(path): is a folder, which Manicule doesn't open") }
        do {
            let type = try url.resourceValues(forKeys: [.contentTypeKey]).contentType
            if isPlain(url) {
                try openPlain(url)
            } else if type?.conforms(to: .plainText) == true {
                NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, _ in }
            } else {
                return done(nil, "\(path): isn't a text file")
            }
            wait(100)
        } catch { done(nil, "\(path): \(error.localizedDescription)") }
    }
}

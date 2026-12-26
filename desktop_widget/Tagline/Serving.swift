// Serving — the app's side of the tagline command: what each request does to the windows.

import AppKit

extension Desk {
    /// Starts answering scripts, and sees to it that whatever Tagline runs finds the tagline
    /// command and your scripts. Say this before anything is run, since commands and the
    /// shells in win windows start with the app's own environment.
    func startServing() {
        let resources = Bundle.main.resourcePath ?? ""
        let socket = (Words.path as NSString).deletingLastPathComponent + "/socket"
        setenv("PATH", Scripts.path(ProcessInfo.processInfo.environment["PATH"], adding: [resources + "/bin", Scripts.folder]), 1)
        setenv(Remote.variable, socket, 1)
        do {
            try Scripts.prepare(from: resources + "/scripts")
            try Remote.serve(at: socket) { [weak self] request, reply in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        guard let self else { return reply(Remote.Reply(problem: "Tagline is closing")) }
                        self.answer(request, reply)
                    }
                }
            }
        } catch {
            report("Scripts can't work Tagline's windows: \((error as? Remote.Problem)?.description ?? error.localizedDescription)\n")
        }
    }

    func openScripts(in column: ColumnView?) {
        do { try Scripts.prepare(from: nil) } catch { return report("Scripts: \(error.localizedDescription)\n") }
        open(Scripts.folder + "/", in: column, jumping: false)
    }

    private func answer(_ request: Remote.Request, _ reply: @escaping @Sendable (Remote.Reply) -> Void) {
        func refuse(_ why: String) { reply(Remote.Reply(problem: why)) }
        switch request.verb {
        case .list:
            let lines = panes.map { "\($0.id)\t\($0.buffer.path)\($0.buffer.dirty ? "\tchanged" : "")\n" }
            return reply(Remote.Reply(output: lines.joined()))
        case .open:
            // Without taking the keyboard, since you may be typing somewhere else by now.
            if let pane = pane(for: request.words) {
                pane.column?.show(pane)
                return reply(Remote.Reply(output: "\(pane.id)\n"))
            }
            guard let buffer = read(request.words, reportingTo: Names.folder(of: request.words), creating: true) else {
                return refuse("\(request.words): can't be opened as text")
            }
            return reply(Remote.Reply(output: "\(add(buffer).id)\n"))
        default: break
        }

        guard let id = request.window else { return refuse("which window? Give its number, from tagline list") }
        guard let pane = panes.first(where: { $0.id == id }) else { return refuse("there's no window \(id)") }
        let buffer = pane.buffer, text = request.text ?? ""
        switch request.verb {
        case .read:
            reply(Remote.Reply(output: buffer.snapshot as String))
        case .write, .add:
            // Those texts aren't anyone's to change: a shell and a folder keep them.
            if buffer.win != nil { return refuse("window \(id) has a shell in it") }
            if buffer.isFolder { return refuse("window \(id) is a folder") }
            // As an edit, so that Undo takes it back.
            let end = buffer.storage.length, whole = request.verb == .write
            pane.body.breakUndoCoalescing()
            buffer.step { pane.body.replace(NSRange(location: whole ? 0 : end, length: whole ? end : 0), with: text) }
            if whole { pane.body.select(NSRange()) }
            reply(Remote.Reply())
        case .run:
            let first = String(request.words.prefix { !$0.isWhitespace })
            guard Desk.builtIn.contains(first) else {
                return refuse("\(first) isn't one of Tagline's commands; a script can run it itself")
            }
            // Edit takes a while, and what it prints is for the script.
            if first == "Edit" {
                return edit(pane, request.words.dropFirst(first.count).trimmingCharacters(in: .whitespaces)) { output, problem in
                    reply(Remote.Reply(output: output, problem: problem))
                }
            }
            if ["Cut", "Paste", "Get"].contains(first) {
                buffer.scripted = true
                execute(request.words, in: pane.tagView.text, expanded: true)
                buffer.scripted = false
            } else {
                execute(request.words, in: pane.tagView.text, expanded: true)
            }
            reply(Remote.Reply())
        case .list, .open: break
        }
    }
}

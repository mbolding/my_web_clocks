// Extras — the commands that reach outside the text: your own words, timers and alarms,
// mail and sharing.

import AppKit

extension Desk {
    /// Every built-in command that takes plain text after it.
    static let builtIn: Set<String> = [
        "Cut", "Snarf", "Copy", "Paste", "Undo", "Redo", "New", "Newcol", "Del", "Delete", "Delcol", "Sort", "Zerox",
        "Get", "Put", "Putall", "Look", "Edit", "Font", "Tab", "Indent", "ID", "Kill", "Dump", "Load", "Help", "Exit",
        "win", "Local", "Words", "Timer", "Alarm", "Mail", "Share",
    ]

    static let wordsPath = (Session.path as NSString).deletingLastPathComponent + "/words"

    /// Your words as last saved.
    var words: Words { Words((try? String(contentsOfFile: Desk.wordsPath, encoding: .utf8)) ?? "") }

    func openWords(in column: ColumnView?) {
        let text = try? String(contentsOfFile: Desk.wordsPath, encoding: .utf8)
        let missing = !FileManager.default.fileExists(atPath: Desk.wordsPath)
        if missing || text?.allSatisfy(\.isWhitespace) == true {
            do { try Words.standard.write(toFile: Desk.wordsPath, atomically: true, encoding: .utf8) } catch {
                return report("Words: \(error.localizedDescription)\n")
            }
            // One left open and saved empty shows what's in it now.
            if let pane = pane(for: Desk.wordsPath), !pane.buffer.dirty, let file = try? FileText(path: Desk.wordsPath) {
                pane.buffer.load(file, from: Desk.wordsPath, keepingUndoIn: pane)
            }
        }
        open(Desk.wordsPath, in: column, jumping: false)
    }

    // MARK: - Timers

    func timer(_ rest: String, in folder: String) {
        if rest.isEmpty { return listTimers(in: folder) }
        if rest == "stop" {
            let count = Bell.waiting.count
            Bell.stopAll()
            return report(count == 0 ? "no timers or alarms\n" : "stopped \(count == 1 ? "the one" : "all \(count)") that \(count == 1 ? "was" : "were") set\n", in: folder)
        }
        guard let (seconds, label) = Times.length(rest) else {
            return report("Timer: say how long, up to a day, as in Timer 5, Timer 90s, Timer 1.5h or Timer 4:30\n", in: folder)
        }
        set(Bell(name: label.isEmpty ? "Timer" : label, detail: Times.written(seconds), date: Date() + Double(seconds)), in: folder)
    }

    func alarm(_ rest: String, in folder: String) {
        if rest.isEmpty { return listTimers(in: folder) }
        guard let (date, label) = Times.clock(rest, after: Date()) else {
            return report("Alarm: say when, as in Alarm 6:30, Alarm 18:45 or Alarm 7am\n", in: folder)
        }
        set(Bell(name: label.isEmpty ? "Alarm" : label, detail: Desk.time(date), date: date), in: folder)
    }

    private func set(_ bell: Bell, in folder: String) {
        bell.start { [weak self] in
            NSSound(named: "Glass")?.play()
            NSApp.requestUserAttention(.criticalRequest)
            self?.report("\(bell.name): time's up (\(bell.detail))\n", in: folder)
        }
        report("\(bell.name): set for \(Desk.time(bell.date))\n", in: folder)
    }

    private func listTimers(in folder: String) {
        let lines = Bell.waiting.sorted { $0.date < $1.date }.map { bell in
            "\(bell.name): \(Desk.time(bell.date)), in \(Times.written(max(1, Int(bell.date.timeIntervalSinceNow.rounded()))))\n"
        }
        report(lines.isEmpty ? "no timers or alarms\n" : lines.joined(), in: folder)
    }

    private static func time(_ date: Date) -> String {
        let time = date.formatted(date: .omitted, time: .standard)
        return Calendar.current.isDateInToday(date) ? time : time + " tomorrow"
    }

    // MARK: - Mail and sharing

    /// Starts a message in your mail app, for you to finish and send.
    func mail(_ rest: String, in folder: String) {
        let name = String(rest.prefix { !$0.isWhitespace })
        guard let address = words.address(of: name) else {
            return report("Mail: say who to, an address or one of your words, as in Mail ann@example.com lunch\n", in: folder)
        }
        let subject = rest.dropFirst(name.count).trimmingCharacters(in: .whitespaces)
        let to = address.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "@._-,"))) ?? ""
        guard let url = URL(string: "mailto:\(to)" + (subject.isEmpty ? "" : "?subject=" + Words.encoded(subject))) else { return }
        NSWorkspace.shared.open(url)
    }

    /// Offers the Mac's share menu for what follows, or the selection, or the whole window.
    func share(_ rest: String, from view: PaneText, of pane: PaneView?, in folder: String) {
        let selected = pane?.body.selectedText ?? ""
        let text = !rest.isEmpty ? rest : !selected.isEmpty ? selected : pane?.buffer.text as String? ?? ""
        guard !text.isEmpty else { return report("Share: nothing to share\n", in: folder) }
        let place = view.rect(of: view.selectedRange()).intersection(view.visibleRect)
        NSSharingServicePicker(items: [text]).show(relativeTo: place.isEmpty ? view.visibleRect : place, of: view, preferredEdge: .maxY)
    }
}

/// A timer or alarm that's waiting. They go by the clock on the wall, so one that comes due
/// while the Mac sleeps goes off when it wakes.
@MainActor
final class Bell {
    private(set) static var waiting: [Bell] = []
    /// Keeps macOS from slowing the app down, and so being late, while one is waiting.
    private static var activity: NSObjectProtocol?

    let name: String, detail: String, date: Date
    private var source: DispatchSourceTimer?

    init(name: String, detail: String, date: Date) { (self.name, self.detail, self.date) = (name, detail, date) }

    func start(_ ring: @escaping @MainActor () -> Void) {
        let source = DispatchSource.makeTimerSource(queue: .main)
        source.schedule(wallDeadline: .now() + date.timeIntervalSinceNow)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                self?.stop()
                ring()
            }
        }
        self.source = source
        Bell.waiting.append(self)
        if Bell.activity == nil {
            Bell.activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "A timer is running")
        }
        source.resume()
    }

    private func stop() {
        source?.cancel()
        Bell.waiting.removeAll { $0 === self }
        if Bell.waiting.isEmpty, let activity = Bell.activity {
            ProcessInfo.processInfo.endActivity(activity)
            Bell.activity = nil
        }
    }

    static func stopAll() { for bell in waiting { bell.stop() } }
}

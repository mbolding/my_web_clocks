// Terminal — the shell that runs on in a win window. It's given a terminal (a pty) so that
// it prompts and its programs behave, but one that only writes text: there's no moving the
// cursor about. What you type stays in the window as you typed it and goes to the shell a
// line at a time, so the terminal's own echo of it is taken out again.

import Foundation

/// Takes out of a program's output the echo of what was just sent to it.
struct Echo {
    private struct Line {
        var bytes: [UInt8]
        var until: Date
    }

    /// Echoes can be late, but one that never comes mustn't swallow something else later.
    static let patience = 1.0
    private var expected: [Line] = []
    /// The end of the output so far, where it may be the start of an echo.
    private var held: [UInt8] = []

    var waiting: Bool { !expected.isEmpty || !held.isEmpty }

    mutating func expect(_ sent: Data, now: Date = Date()) {
        let lines = sent.split(separator: 10, omittingEmptySubsequences: false)
        for (index, line) in lines.enumerated() {
            let bytes = Array(line) + (index < lines.count - 1 ? [10] : [])
            if !bytes.isEmpty { expected.append(Line(bytes: bytes, until: now + Self.patience)) }
        }
    }

    /// Passes output on without the echoes in it. Call it with nothing to let go of what's
    /// been held back too long.
    mutating func filter(_ output: Data, now: Date = Date()) -> Data {
        var bytes = held + output, shown = Data()
        held = []
        while let line = expected.first {
            if now > line.until {
                expected.removeFirst()
                continue
            }
            guard let found = Self.find(line.bytes, in: bytes) else { break }
            shown.append(contentsOf: bytes[..<found.lowerBound])
            bytes.removeSubrange(..<found.upperBound)
            guard found.whole else {
                held = found.partial
                return shown
            }
            expected.removeFirst()
        }
        shown.append(contentsOf: bytes)
        return shown
    }

    /// Where a line is echoed, its newline perhaps having grown a return; or where the
    /// output ends part of the way through it.
    private static func find(_ line: [UInt8], in bytes: [UInt8]) -> (lowerBound: Int, upperBound: Int, whole: Bool, partial: [UInt8])? {
        for start in bytes.indices {
            var at = start, matched = 0
            while at < bytes.count, matched < line.count {
                if bytes[at] == line[matched] { matched += 1 } else if bytes[at] != 13 || matched == 0 { break }
                at += 1
            }
            if matched == line.count { return (start, at, true, []) }
            if at == bytes.count, matched > 0 { return (start, at, false, Array(bytes[start...])) }
        }
        return nil
    }
}

/// Turns what a program writes to a terminal into changes at the end of a text: a return
/// starts the line again, as progress bars do, and a backspace takes a character back.
struct Printed {
    struct Change: Equatable {
        /// How much to take off the end first, in UTF-16 units.
        var back = 0
        var text = ""
    }

    private var bytes = Data()
    private var pending = ""
    private var line = ""
    private var returned = false

    /// Forgets the line it was on, since something else has been written after it.
    mutating func newLine() { (line, returned) = ("", false) }

    mutating func take(_ data: Data) -> Change {
        bytes.append(data)
        let whole = ShellCommand.wholeCharacters(bytes)
        var text = pending + String(decoding: bytes.prefix(whole), as: UTF8.self)
        bytes = Data(bytes.dropFirst(whole))
        pending = ""
        // An escape sequence cut short waits for the rest of it, within reason.
        if let escape = text.lastIndex(of: "\u{1B}"), text.distance(from: escape, to: text.endIndex) < 200,
           Self.unfinished(text[escape...]) {
            pending = String(text[escape...])
            text = String(text[..<escape])
        }
        text = ShellCommand.plain(text)

        var change = Change()
        for character in text.unicodeScalars {
            switch character {
            case "\r":
                returned = true
            case "\n":
                change.text.unicodeScalars.append(character)
                newLine()
            case "\u{8}":
                if let last = line.popLast() { erase(String(last), from: &change) }
            case _ where character.value < 32 && character != "\t" || character.value == 127:
                break
            default:
                if returned {
                    erase(line, from: &change)
                    newLine()
                }
                change.text.unicodeScalars.append(character)
                line.unicodeScalars.append(character)
            }
        }
        // A line that never ends needn't be remembered whole.
        if line.utf16.count > 10_000 { line = String(line.suffix(5_000)) }
        return change
    }

    private func erase(_ text: String, from change: inout Change) {
        let length = text.utf16.count, here = min(length, change.text.utf16.count)
        change.text = String(decoding: Array(change.text.utf16.dropLast(here)), as: UTF16.self)
        change.back += length - here
    }

    private static let whole = try! NSRegularExpression(pattern: "^\u{1B}(?:\\[[0-?]*[ -/]*[@-~]|\\][^\u{7}\u{1B}]*(?:\u{7}|\u{1B}\\\\)|[@-Z\\\\^_=>78])")

    private static func unfinished(_ escape: Substring) -> Bool {
        let text = String(escape)
        return text.count == 1 || "[]".contains(text[text.index(after: text.startIndex)])
            && whole.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) == nil
    }
}

final class Terminal: @unchecked Sendable {
    struct Problem: Error, CustomStringConvertible { let description: String }

    /// The program's name, which the window's is made from.
    let name: String
    private let master: Int32
    private let process: pid_t
    /// Whether it's zsh waiting for commands, not one run by it.
    private let isZsh: Bool
    private let isShell: Bool
    private let lock = NSLock()
    private var echo = Echo()
    private var unsent = Data()
    private var closing = false
    private var status: Int32?
    private var closed = false

    /// Starts your shell, or a command in it, in a terminal of its own.
    init(_ command: String = "", folder: String, environment: [String: String] = [:]) throws {
        var all = ProcessInfo.processInfo.environment
        // No cursor to move and nothing to page with.
        all["TERM"] = "dumb"
        all["PAGER"] = "cat"
        all["GIT_PAGER"] = "cat"
        // These would have the shell take this for Apple's Terminal.
        for name in ["TERM_PROGRAM", "TERM_PROGRAM_VERSION", "TERM_SESSION_ID"] { all[name] = nil }
        // An app opened from the Finder isn't told the language, and without one ls and the
        // like print ? for an accented letter.
        if ["LC_ALL", "LC_CTYPE", "LANG"].allSatisfy({ (all[$0] ?? "").isEmpty }) { all["LANG"] = Self.language }
        all.merge(environment) { $1 }
        let (path, arguments) = Self.shell(all["SHELL"] ?? "")
        all["SHELL"] = path
        let shellName = (path as NSString).lastPathComponent
        name = command.split(whereSeparator: \.isWhitespace).first.map { ($0 as NSString).lastPathComponent } ?? shellName

        let master = posix_openpt(O_RDWR | O_NOCTTY)
        guard master >= 0, grantpt(master) == 0, unlockpt(master) == 0, let slave = ptsname(master).map({ String(cString: $0) }) else {
            let why = String(cString: strerror(errno))
            if master >= 0 { _ = close(master) }
            throw Problem(description: "no terminal: \(why)")
        }
        _ = fcntl(master, F_SETFD, FD_CLOEXEC)
        // Held only until the shell has it, so that its end can be seen.
        let held = open(slave, O_RDWR | O_NOCTTY)
        _ = fcntl(held, F_SETFD, FD_CLOEXEC)
        defer { if held >= 0 { _ = close(held) } }
        var mode = termios()
        if tcgetattr(held, &mode) == 0 {
            mode.c_oflag &= ~tcflag_t(ONLCR)
            mode.c_lflag |= tcflag_t(ECHO | ICANON | ISIG)
            mode.c_iflag |= tcflag_t(IUTF8)
            _ = tcsetattr(held, TCSANOW, &mode)
        }

        #if canImport(Darwin)
        var actions: posix_spawn_file_actions_t?, attributes: posix_spawnattr_t?
        #else
        var actions = posix_spawn_file_actions_t(), attributes = posix_spawnattr_t()
        #endif
        posix_spawn_file_actions_init(&actions)
        posix_spawnattr_init(&attributes)
        defer {
            posix_spawn_file_actions_destroy(&actions)
            posix_spawnattr_destroy(&attributes)
        }
        posix_spawn_file_actions_addchdir_np(&actions, Folder.isFolder(folder) ? folder : Names.home)
        posix_spawn_file_actions_addopen(&actions, 0, slave, O_RDWR, 0)
        posix_spawn_file_actions_adddup2(&actions, 0, 1)
        posix_spawn_file_actions_adddup2(&actions, 0, 2)
        var signals = sigset_t()
        sigemptyset(&signals)
        posix_spawnattr_setsigmask(&attributes, &signals)
        for signal in [SIGINT, SIGQUIT, SIGTERM, SIGHUP, SIGPIPE, SIGTSTP, SIGTTIN, SIGTTOU, SIGCHLD] { sigaddset(&signals, signal) }
        posix_spawnattr_setsigdefault(&attributes, &signals)
        var flags = Int32(POSIX_SPAWN_SETSIGMASK) | Int32(POSIX_SPAWN_SETSIGDEF)
        #if canImport(Darwin)
        flags |= Int32(POSIX_SPAWN_SETSID) | Int32(POSIX_SPAWN_CLOEXEC_DEFAULT)
        #else
        flags |= 0x80
        #endif
        posix_spawnattr_setflags(&attributes, Int16(flags))

        // The first terminal that the leader of a session opens becomes the one it's run from,
        // which is what lets Control-C reach what's running. On a Mac the opening above, done
        // while it's being started, doesn't count, and zsh doesn't see to it itself. So sh
        // opens it once more and then turns into the shell.
        let words = ["sh", "-c", ": <\"$0\"; exec \"$@\"", slave, path] + (command.isEmpty ? arguments : ["-l", "-c", command])
        var argv = words.map { strdup($0) } + [nil], envp = all.map { strdup("\($0)=\($1)") } + [nil]
        defer { for pointer in argv + envp { free(pointer) } }
        var id = pid_t()
        let failure = posix_spawn(&id, "/bin/sh", &actions, &attributes, &argv, &envp)
        guard failure == 0 else {
            _ = close(master)
            throw Problem(description: "/bin/sh: \(String(cString: strerror(failure)))")
        }
        _ = fcntl(master, F_SETFL, fcntl(master, F_GETFL) | O_NONBLOCK)
        (self.master, process) = (master, id)
        isShell = command.isEmpty
        isZsh = command.isEmpty && shellName == "zsh"
    }

    private static var language: String {
        let yours = Locale.current.identifier.prefix { $0 != "@" } + ".UTF-8"
        return FileManager.default.fileExists(atPath: "/usr/share/locale/\(yours)") ? String(yours) : "en_US.UTF-8"
    }

    /// Your shell and how to start it without it editing lines itself, which is this
    /// window's work. One that can't be told so is stood in for.
    private static func shell(_ wanted: String) -> (String, [String]) {
        // Before a prompt zsh goes back to the start of the line, which here would wipe out
        // the end of any output without a newline, so it's told not to.
        let known = ["zsh": ["+Z", "-o", "nopromptcr", "-o", "nopromptsp", "-l", "-i"], "bash": ["--noediting", "-l", "-i"],
                     "sh": ["+o", "emacs", "-i"], "dash": ["-i"], "ksh": ["-l", "-i"]]
        #if canImport(Darwin)
        // Apple's old bash, which is its sh too, can run stray memory as commands when
        // Control-C is pressed at a prompt it isn't editing. A newer one of your own is fine.
        let wanted = ["/bin/bash", "/bin/sh"].contains(wanted) ? "/bin/zsh" : wanted
        #endif
        for path in [wanted, "/bin/zsh", "/bin/sh"] {
            if let arguments = known[(path as NSString).lastPathComponent], FileManager.default.isExecutableFile(atPath: path) {
                return (path, arguments)
            }
        }
        return ("/bin/sh", ["-i"])
    }

    /// Hands over what it writes, on the calling thread, which mustn't be the main one,
    /// until it ends or is closed. Gives its exit status, or nil if it was closed.
    func run(output: (Data) -> Void) -> Int32? {
        DispatchQueue.global().async { [self] in
            var raw: Int32 = 0
            while waitpid(process, &raw, 0) < 0, errno == EINTR {}
            lock.lock()
            // The low bits name the signal that ended it, if one did.
            status = raw & 0x7F == 0 ? raw >> 8 & 0xFF : 128 + raw & 0x7F
            lock.unlock()
        }
        var buffer = [UInt8](repeating: 0, count: 1 << 16), hungUp = false
        while true {
            lock.lock()
            let (stop, ended, writing, patient) = (closing, status, !unsent.isEmpty, echo.waiting)
            lock.unlock()
            if stop { break }
            var ready = pollfd(fd: hungUp ? -1 : master, events: Int16(POLLIN | (writing ? POLLOUT : 0)), revents: 0)
            _ = poll(&ready, 1, hungUp || ended != nil ? 20 : patient || writing ? 50 : 100)
            var count = 0
            if !hungUp, ready.revents & Int16(POLLIN | POLLHUP | POLLERR) != 0 {
                // A terminal gives only a little at a time, so take all there is.
                while count < buffer.count {
                    let more = buffer.withUnsafeMutableBytes { read(master, $0.baseAddress! + count, $0.count - count) }
                    // Once all have let go of it, there's no one there.
                    if more == 0 || more < 0 && errno != EAGAIN && errno != EINTR { hungUp = true }
                    if more <= 0 { break }
                    count += more
                }
            }
            if ready.revents & Int16(POLLOUT) != 0 { flush() }
            lock.lock()
            let shown = echo.filter(Data(buffer.prefix(count)))
            lock.unlock()
            if !shown.isEmpty { output(shown) }
            // Something it left in the background may keep the terminal open for good.
            if ended != nil, count == 0 { break }
        }
        lock.lock()
        closed = true
        let result = closing ? nil : status
        _ = close(master)
        lock.unlock()
        return result
    }

    // MARK: - Sending

    /// Sends it something typed. `echoed` is false for a password, which won't come back.
    func send(_ text: String, echoed: Bool = true) {
        lock.lock()
        defer { lock.unlock() }
        guard !closed else { return }
        let (data, back) = pieces(Data(text.utf8))
        if echoed { echo.expect(back) }
        let first = unsent.isEmpty
        unsent.append(data)
        if first { write() }
    }

    /// What to send, and what of it comes back. The Mac's terminals drop whatever goes past
    /// 1024 bytes of a line, its newline too, so a longer one is handed over in pieces, with
    /// a Control-D after each, which there only means to pass on what's come so far.
    private func pieces(_ data: Data) -> (sent: Data, back: Data) {
        #if canImport(Darwin)
        let most = 900
        var mode = termios()
        guard data.count > most, tcgetattr(master, &mode) == 0, mode.c_lflag & tcflag_t(ICANON) != 0 else { return (data, data) }
        let end = withUnsafeBytes(of: mode.c_cc) { $0[Int(VEOF)] }
        var sent = Data(), back = Data(), length = 0
        for byte in data {
            if length == most, byte != 10 {
                sent.append(end)
                // It's shown as ^D and then backed over.
                back.append(contentsOf: [94, end ^ 64, 8, 8])
                length = 0
            }
            sent.append(byte)
            back.append(byte)
            length = byte == 10 ? 0 : length + 1
        }
        return (sent, back)
        #else
        return (data, data)
        #endif
    }

    /// Control-C. When it isn't editing lines itself, zsh at its prompt throws away the next
    /// line after one and says nothing until then, so it's given an empty line to lose.
    func interrupt() {
        let waiting = isZsh && busyWith == nil
        send(waiting ? "\u{3}\n" : "\u{3}", echoed: false)
    }

    private func flush() {
        lock.lock()
        defer { lock.unlock() }
        write()
    }

    /// Gives the terminal a little, if it has room; the rest goes once the echo of that has
    /// been read, since it drops any echo it has no room to keep.
    private func write() {
        while !unsent.isEmpty {
            let count = unsent.prefix(512).withUnsafeBytes { bytes in
                #if canImport(Darwin)
                Darwin.write(master, bytes.baseAddress, bytes.count)
                #else
                Glibc.write(master, bytes.baseAddress, bytes.count)
                #endif
            }
            if count > 0 { unsent = Data(unsent.dropFirst(count)) }
            if count >= 0 || errno != EINTR { return }
        }
    }

    // MARK: - What it's doing

    private func ask<T>(_ nothing: T, _ question: (Int32) -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return closed ? nothing : question(master)
    }

    /// Whether what's typed now shouldn't be seen: something reading a line has turned its
    /// echo off, as sudo does.
    var hidesTyping: Bool {
        ask(false) { terminal in
            var mode = termios()
            guard tcgetattr(terminal, &mode) == 0 else { return false }
            return mode.c_lflag & tcflag_t(ECHO) == 0 && mode.c_lflag & tcflag_t(ICANON) != 0
        }
    }

    /// Whether a prompt is for a password. One asked for at the far end of an ssh can only
    /// be told by what it says.
    static func asksForPassword(_ line: String) -> Bool {
        line.range(of: "(password|passphrase|passcode|verification code)[^\\n]*[:?]\\s*$", options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Whether your shell is waiting for a command, and not something run in it or in place
    /// of it.
    var isShellWaiting: Bool { isShell && busyWith == nil }

    /// What's running in it, if that isn't just the shell waiting.
    var busyWith: String? {
        let front = ask(pid_t(0)) { tcgetpgrp($0) }
        guard front > 0, front != process else { return nil }
        #if canImport(Darwin)
        var name = [CChar](repeating: 0, count: 256)
        if proc_name(front, &name, 256) > 0 { return String(cString: name) }
        #endif
        return "a command"
    }

    /// The folder the shell has gone to, with a slash on the end.
    var folder: String? {
        #if canImport(Darwin)
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard ask(false, { _ in proc_pidinfo(process, PROC_PIDVNODEPATHINFO, 0, &info, size) == size }) else { return nil }
        let path = withUnsafeBytes(of: &info.pvi_cdir.vip_path) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        #else
        let path = ask("", { _ in (try? FileManager.default.destinationOfSymbolicLink(atPath: "/proc/\(process)/cwd")) ?? "" })
        #endif
        return path.isEmpty ? nil : path.hasSuffix("/") ? path : path + "/"
    }

    /// Tells it how many characters fit, for ls and the like to lay their columns out by.
    func resize(columns: Int, rows: Int) {
        ask(()) { terminal in
            var size = winsize(ws_row: UInt16(clamping: max(2, rows)), ws_col: UInt16(clamping: max(10, columns)), ws_xpixel: 0, ws_ypixel: 0)
            _ = ioctl(terminal, UInt(TIOCSWINSZ), &size)
        }
    }

    /// Hangs up, which ends the shell and what it's running, as closing a Terminal window does.
    func hangUp() {
        lock.lock()
        defer { lock.unlock() }
        closing = true
        guard !closed, status == nil else { return }
        let front = tcgetpgrp(master)
        if front > 0, front != process { _ = kill(-front, SIGHUP) }
        _ = kill(-process, SIGHUP)
    }
}

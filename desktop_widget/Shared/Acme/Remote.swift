// Remote — how a script works the windows of the app that ran it, Tagline or Manicule, after
// Acme's file server but smaller: one command, tagline, that lists, opens, reads and changes
// them. It's the app's own program, run
// by the few lines in Resources/bin/tagline, and it asks the app through a socket that only
// you can open. Everything here is Foundation, so it can be tested without a Mac.

import Foundation

enum Remote {
    /// The variable that tells a command where the socket is.
    static let variable = "TAGLINE"
    /// What the app is started with to be the command instead.
    static let flag = "--script"

    private static var app: String { ProcessInfo.processInfo.processName }

    static let usage = """
    usage: tagline list                    every window: its number, name, and "changed" if it isn't saved
           tagline open name               open a file, folder or new window, and print its number
           tagline read [window]           print a window's text
           tagline write [window]          replace a window's text with the input
           tagline add [window]            add the input to the end of a window
           tagline run [window] command    run one of the app's own commands there, as in: tagline run Edit ,d
    Without a number, it's the window the script was run from, $winid.

    """

    struct Problem: Error, Equatable, CustomStringConvertible { let description: String }

    enum Verb: String, Codable { case list, open, read, write, add, run }

    struct Request: Codable, Equatable {
        var verb: Verb
        var window: Int?
        /// The name to open, as a whole path, or the command to run.
        var words = ""
        var text: String?

        /// What was asked for, or nil if it doesn't make sense.
        init?(_ arguments: [String], folder: String, window: Int?) {
            guard let first = arguments.first, let verb = Verb(rawValue: first) else { return nil }
            self.verb = verb
            var rest = Array(arguments.dropFirst())
            switch verb {
            case .list:
                guard rest.isEmpty else { return nil }
            case .open:
                guard rest.count == 1, !rest[0].isEmpty else { return nil }
                words = Names.path(rest[0], in: folder.hasSuffix("/") ? folder : folder + "/")
            case .read, .write, .add, .run:
                self.window = window
                if let number = rest.first.flatMap({ Int($0) }) {
                    self.window = number
                    rest.removeFirst()
                }
                words = rest.joined(separator: " ")
                guard verb == .run ? !words.isEmpty : rest.isEmpty else { return nil }
            }
        }
    }

    struct Reply: Codable, Equatable {
        var output = ""
        var problem: String?
    }

    // MARK: - The command

    /// Does what the arguments say and gives the exit status.
    static func command(_ arguments: [String]) -> Int32 {
        let environment = ProcessInfo.processInfo.environment
        func complain(_ text: String) { try? FileHandle.standardError.write(contentsOf: Data(text.utf8)) }
        guard var request = Request(arguments, folder: FileManager.default.currentDirectoryPath,
                                    window: environment["winid"].flatMap { Int($0) }) else {
            complain(usage)
            return 2
        }
        do {
            guard let path = environment[variable] else { throw Problem(description: "only works in what Tagline or Manicule runs") }
            // All of it first, so that a window can be read and written in one pipeline.
            if [.write, .add].contains(request.verb) {
                request.text = String(decoding: try FileHandle.standardInput.readToEnd() ?? Data(), as: UTF8.self)
            }
            let reply = try ask(request, at: path)
            try FileHandle.standardOutput.write(contentsOf: Data(reply.output.utf8))
            if let problem = reply.problem { throw Problem(description: problem) }
            return 0
        } catch {
            complain("tagline: \((error as? Problem)?.description ?? error.localizedDescription)\n")
            return 1
        }
    }

    static func ask(_ request: Request, at path: String) throws -> Reply {
        let socket = try makeSocket()
        defer { close(socket) }
        guard try withAddress(path, { connect(socket, $0, $1) }) == 0 else { throw Problem(description: "\(app) isn't answering") }
        let sent = send(try JSONEncoder().encode(request) + [newline], to: socket)
        shutdown(socket, Int32(SHUT_WR))
        guard sent, let reply = try? JSONDecoder().decode(Reply.self, from: receive(from: socket)) else {
            throw Problem(description: "\(app) went away")
        }
        return reply
    }

    // MARK: - The app's end

    /// Starts answering scripts, with the socket in the folder given, and sees to it that what
    /// the app runs finds the tagline command and your scripts. Say this before anything is
    /// run, since commands start with the app's own environment.
    static func start(in folder: String, answer: @escaping @Sendable (Request, @escaping @Sendable (Reply) -> Void) -> Void) throws {
        let bin = (Bundle.main.resourcePath ?? "") + "/bin", socket = folder + "/socket"
        setenv("PATH", Scripts.path(ProcessInfo.processInfo.environment["PATH"], adding: [bin, Scripts.folder]), 1)
        setenv(variable, socket, 1)
        try Scripts.prepare()
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try serve(at: socket, answer: answer)
    }

    /// Answers commands for as long as the app runs. `answer` is called on a thread of the
    /// request's own, and must call what it's given once, from any thread.
    static func serve(at path: String, answer: @escaping @Sendable (Request, @escaping @Sendable (Reply) -> Void) -> Void) throws {
        let socket = try makeSocket()
        unlink(path)
        // Only you can open it.
        let mask = umask(0o177)
        let bound = try withAddress(path) { bind(socket, $0, $1) }
        umask(mask)
        guard bound == 0, listen(socket, 16) == 0 else {
            let why = String(cString: strerror(errno))
            close(socket)
            throw Problem(description: why)
        }
        Thread.detachNewThread {
            while true {
                let caller = accept(socket, nil, nil)
                guard caller >= 0 else {
                    // Too many files open, say; don't spin until there's room.
                    if errno != EINTR, errno != ECONNABORTED { usleep(100_000) }
                    continue
                }
                prepare(caller)
                Thread.detachNewThread {
                    defer { close(caller) }
                    guard let request = try? JSONDecoder().decode(Request.self, from: receive(from: caller, line: true)) else { return }
                    let box = Box(), done = DispatchSemaphore(value: 0)
                    answer(request) { box.reply = $0; done.signal() }
                    done.wait()
                    if let data = try? JSONEncoder().encode(box.reply) { _ = send(data, to: caller) }
                }
            }
        }
    }

    private final class Box: @unchecked Sendable { var reply = Reply() }

    // MARK: - Sockets

    private static func makeSocket() throws -> Int32 {
        #if canImport(Darwin)
        let new = socket(AF_UNIX, SOCK_STREAM, 0)
        #else
        let new = socket(AF_UNIX, Int32(SOCK_STREAM.rawValue), 0)
        #endif
        guard new >= 0 else { throw Problem(description: String(cString: strerror(errno))) }
        prepare(new)
        return new
    }

    private static func prepare(_ socket: Int32) {
        // A command started meanwhile mustn't hold it open.
        _ = fcntl(socket, F_SETFD, FD_CLOEXEC)
        #if canImport(Darwin)
        // A script stopped before it hears back shouldn't take the app down with it.
        var on: Int32 = 1
        setsockopt(socket, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        #endif
    }

    private static func withAddress(_ path: String, _ use: (UnsafePointer<sockaddr>, socklen_t) -> Int32) throws -> Int32 {
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        let bytes = Array(path.utf8)
        guard bytes.count < MemoryLayout.size(ofValue: address.sun_path) else { throw Problem(description: "\(path): too long a path for a socket") }
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        return withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { use($0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
    }

    private static func send(_ data: Data, to socket: Int32) -> Bool {
        #if canImport(Darwin)
        let flags: Int32 = 0
        #else
        let flags = Int32(MSG_NOSIGNAL)
        #endif
        return data.withUnsafeBytes { bytes in
            var sent = 0
            while sent < bytes.count {
                #if canImport(Darwin)
                let count = Darwin.send(socket, bytes.baseAddress! + sent, bytes.count - sent, flags)
                #else
                let count = Glibc.send(socket, bytes.baseAddress! + sent, bytes.count - sent, flags)
                #endif
                if count < 0, errno == EINTR { continue }
                if count <= 0 { return false }
                sent += count
            }
            return true
        }
    }

    /// Ends a request, which has none in it. Shutting down the socket isn't enough: now and
    /// then macOS doesn't pass that on, if it comes just as the app takes the call.
    private static let newline: UInt8 = 10

    /// Everything up to where the other end stops, or up to a newline if it's a `line`.
    private static func receive(from socket: Int32, line: Bool = false) -> Data {
        var data = Data(), buffer = [UInt8](repeating: 0, count: 1 << 16)
        while true {
            let count = recv(socket, &buffer, buffer.count, 0)
            if count < 0, errno == EINTR { continue }
            if count <= 0 { return data }
            data.append(contentsOf: buffer[..<count])
            if line, buffer[count - 1] == newline { return data }
        }
    }
}

/// The folder of your own scripts, beside the words file. Tagline and Manicule share it.
enum Scripts {
    static let folder = (Words.path as NSString).deletingLastPathComponent + "/scripts"

    /// Makes the folder, and puts the examples in it, each only once: one you've changed stays
    /// changed and one you've thrown away stays gone, while a newer app can still bring more.
    static func prepare() throws {
        let files = FileManager.default, list = folder + "/.examples"
        // The first version had only todo and kept no list.
        let given = (try? String(contentsOfFile: list, encoding: .utf8))?.split(separator: "\n").map(String.init)
            ?? (files.fileExists(atPath: folder) ? ["todo"] : [])
        let new = examples.filter { !given.contains($0.name) }
        guard !new.isEmpty else { return try describe() }
        try files.createDirectory(atPath: folder, withIntermediateDirectories: true)
        for example in new where !files.fileExists(atPath: folder + "/" + example.name) {
            try write(example.text, to: folder + "/" + example.name)
        }
        try (given + new.map(\.name)).map { $0 + "\n" }.joined().write(toFile: list, atomically: true, encoding: .utf8)
        try describe()
    }

    static let readme = folder + "/README.md"
    private static let mark = "written from the comment at the top of each script"

    /// Brings the page that describes your scripts up to date, unless it's one you wrote.
    static func describe() throws {
        let now = try? String(contentsOfFile: readme, encoding: .utf8), new = try description()
        if now == nil && !FileManager.default.fileExists(atPath: readme) || now?.contains(mark) == true && now != new {
            try new.write(toFile: readme, atomically: true, encoding: .utf8)
        }
    }

    /// What README.md says: each script's name, and the comment it starts with.
    static func description() throws -> String {
        var page = """
        # Scripts

        These run by name in Tagline and Manicule. A `|` in front, as in `|table`, puts the text you've selected through a script, `<` puts what it writes at the cursor, and `>` only gives it the selection to read.

        Your project is the git repository the file you're in belongs to, all of it, or just the file's folder if it isn't in one.

        Click a script's name with the right button to read it or change it. This page is \(mark), your own too. To change what it says, change that, and run `Scripts` again.

        """
        for name in try Folder.names(in: folder) where !name.hasSuffix("/") {
            guard let text = try? String(contentsOfFile: folder + "/" + name, encoding: .utf8), text.hasPrefix("#!") else { continue }
            let comment = text.split(separator: "\n", omittingEmptySubsequences: false).dropFirst()
                .prefix { $0.hasPrefix("#") }
                .map { $0.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces) }
            // Its lines run together, but for the blank ones between paragraphs.
            var about = comment.split(separator: "").map { $0.joined(separator: " ") }.joined(separator: "\n\n")
            if about.hasPrefix(name + ":") { about = about.dropFirst(name.count + 1).trimmingCharacters(in: .whitespaces) }
            if about.isEmpty { about = "It doesn't say what it does. A comment on its second line would." }
            page += "\n## [\(name)](\(name))\n\n\(about.prefix(1).uppercased())\(about.dropFirst())\n"
        }
        return page
    }

    /// Writes a new script, ready to run.
    static func write(_ text: String, to path: String) throws {
        try text.write(toFile: path, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
    }

    /// A PATH with more folders on the end, so that nothing in them stands in for a command
    /// of the Mac's own.
    static func path(_ path: String?, adding folders: [String]) -> String {
        let now = (path ?? "/usr/bin:/bin:/usr/sbin:/sbin").split(separator: ":").map(String.init)
        return (now + folders.filter { !now.contains($0) }).joined(separator: ":")
    }

    /// Lets a script saved in the folder be run, which a new file can't be.
    static func allow(_ path: String, text: String) {
        guard path.hasPrefix(folder + "/"), text.hasPrefix("#!") else { return }
        defer { try? describe() }
        let real = FileText.real(path)
        guard let mode = (try? FileManager.default.attributesOfItem(atPath: real))?[.posixPermissions] as? Int, mode & 0o100 == 0 else { return }
        try? FileManager.default.setAttributes([.posixPermissions: mode | 0o100], ofItemAtPath: real)
    }
}

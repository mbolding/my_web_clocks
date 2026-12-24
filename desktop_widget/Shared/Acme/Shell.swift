// Shell — runs a command you asked for, in the window's folder, with your login shell so
// it finds what Terminal would. Nothing else in the app starts a program.

import Foundation

final class ShellCommand: @unchecked Sendable {
    let line: String
    /// The first word, which the top tag shows while it runs and Kill takes.
    let name: String
    private let process = Process()
    private let input: String?
    private let lock = NSLock()
    private var killed = false

    /// A runaway command is stopped once it has written this much.
    static let mostOutput = 4 << 20

    init(_ line: String, folder: String, environment: [String: String] = [:], input: String? = nil) {
        self.line = line
        self.input = input
        name = line.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? line
        var all = ProcessInfo.processInfo.environment
        // There's no terminal here to page or colour for.
        all["TERM"] = "dumb"
        all["PAGER"] = "cat"
        all["GIT_PAGER"] = "cat"
        all.merge(environment) { $1 }
        process.environment = all
        let shell = all["SHELL"] ?? ""
        process.executableURL = URL(fileURLWithPath: FileManager.default.isExecutableFile(atPath: shell) ? shell : "/bin/sh")
        process.arguments = ["-l", "-c", line]
        process.currentDirectoryURL = URL(fileURLWithPath: Folder.isFolder(folder) ? folder : Names.home)
    }

    /// Runs it to the end, on the calling thread, which mustn't be the main one. Each piece
    /// of output is handed over as it comes, and isn't read faster than it's taken.
    /// Without `errors`, what it complains of comes with the rest of its output, in the
    /// order it was written. Gives the exit status; throws if it couldn't start.
    func run(output: @escaping @Sendable (String) -> Void, errors: (@Sendable (String) -> Void)? = nil) throws -> Int32 {
        let out = Pipe(), err = Pipe(), feed = Pipe()
        process.standardOutput = out
        process.standardError = errors == nil ? out : err
        if input == nil { process.standardInput = FileHandle.nullDevice } else { process.standardInput = feed }
        lock.lock()
        guard !killed else { lock.unlock(); return SIGTERM }
        do { try process.run() } catch { lock.unlock(); throw error }
        lock.unlock()

        let group = DispatchGroup()
        if let input {
            let handle = feed.fileHandleForWriting
            #if canImport(Darwin)
            // A command that stops reading early shouldn't take the app down with it.
            _ = fcntl(handle.fileDescriptor, F_SETNOSIGPIPE, 1)
            #endif
            DispatchQueue.global().async(group: group) {
                try? handle.write(contentsOf: Data(input.utf8))
                try? handle.close()
            }
        }
        let complaint = errors ?? output
        for (pipe, take) in [(out, output)] + (errors.map { [(err, $0)] } ?? []) {
            DispatchQueue.global().async(group: group) { [self] in
                read(pipe.fileHandleForReading, to: take, complaint: complaint)
            }
        }
        group.wait()
        process.waitUntilExit()
        return process.terminationStatus
    }

    private func read(_ handle: FileHandle, to take: (String) -> Void, complaint: (String) -> Void) {
        var kept = Data(), total = 0
        while let data = try? handle.read(upToCount: 1 << 16), !data.isEmpty {
            total += data.count
            if total > Self.mostOutput {
                kill()
                complaint("\(name): stopped after \(Self.mostOutput >> 20) MB of output\n")
                break
            }
            kept.append(data)
            // Hold back a character whose bytes haven't all come yet.
            let whole = Self.wholeCharacters(kept)
            if whole > 0 { take(Self.plain(String(decoding: kept.prefix(whole), as: UTF8.self))) }
            kept = Data(kept.dropFirst(whole))
        }
        if !kept.isEmpty { take(Self.plain(String(decoding: kept, as: UTF8.self))) }
    }

    /// Stops it and whatever it started.
    func kill() {
        lock.lock()
        defer { lock.unlock() }
        killed = true
        guard process.isRunning else { return }
        let id = process.processIdentifier
        if getpgid(id) == id { _ = signalGroup(-id) } else { process.terminate() }
    }

    private func signalGroup(_ id: pid_t) -> Int32 {
        #if canImport(Darwin)
        Darwin.kill(id, SIGTERM)
        #else
        Glibc.kill(id, SIGTERM)
        #endif
    }

    /// How many bytes from the start are whole UTF-8 characters.
    static func wholeCharacters(_ data: Data) -> Int {
        let bytes = Array(data.suffix(4))
        for back in 1...4 where back <= bytes.count {
            let byte = bytes[bytes.count - back]
            if byte & 0xC0 == 0x80 { continue }
            let length = byte >= 0xF0 ? 4 : byte >= 0xE0 ? 3 : byte >= 0xC0 ? 2 : 1
            return length > back ? data.count - back : data.count
        }
        return data.count
    }

    private static let escapes = try! NSRegularExpression(pattern: "\u{1B}(?:\\[[0-?]*[ -/]*[@-~]|\\][^\u{7}\u{1B}]*(?:\u{7}|\u{1B}\\\\)|[@-Z\\\\^_])")

    /// Without the colours and cursor moves some programs write even to a pipe.
    static func plain(_ text: String) -> String {
        guard text.contains("\u{1B}") else { return text }
        return escapes.stringByReplacingMatches(in: text, range: NSRange(text.startIndex..., in: text), withTemplate: "")
    }
}

/// What a command wrote, gathered from the threads reading it.
final class Collected: @unchecked Sendable {
    private let lock = NSLock()
    private var pieces = ""

    func add(_ text: String) {
        lock.lock()
        pieces += text
        lock.unlock()
    }

    var text: String {
        lock.lock()
        defer { lock.unlock() }
        return pieces
    }
}

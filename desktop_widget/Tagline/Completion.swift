// Completion — what Tab can make of a half-typed shell command: the names of files and
// folders, from the folder the shell is in, and of commands where one belongs. It works
// from the text and the disk alone and never asks the shell, so it doesn't know your
// aliases or a command's options.

import Foundation

struct Completion: Equatable {
    /// How much of the end of the line to replace, in UTF-16 units, and with what.
    var back = 0
    var text = ""
    /// What it could be, when it's not yet clear and there's nothing sure to add.
    var choices: [String] = []

    /// The word a line ends in, as the shell would read it.
    private struct Word {
        var value = ""
        /// Where its last part, past any slash, starts in the line, and in `value`.
        var start: String.Index, name = 0
        /// The quote it was in there, and the one it's still in.
        var nameQuote: Character?, quote: Character?
        /// Where a command's name goes, not something it's given.
        var isCommand = true
        var foldersOnly = false
        /// Whether it starts with a ~ that stands for the home folder.
        var tilde = false
        /// Whether it ends in something like $HOME.
        var afterValue = false
    }

    private struct Match {
        var name: String
        var folder = false
    }

    /// What Tab does at the end of a line, or nil for nothing.
    static func of(_ line: String, folder: String, home: String, environment: [String: String], commandFolders: [String]) -> Completion? {
        var word = last(in: line, environment: environment)
        if word.value == "~", word.tilde { return Completion(text: "/") }
        // Straight after something like $HOME, where a letter would change its name.
        if word.afterValue, word.value.last == "/" { return nil }
        if word.name > 0, word.value.dropFirst(word.name - 1).first != "/" {
            let path = word.value.hasPrefix("/") ? word.value : folder + word.value
            return word.value.count == word.name && Folder.isFolder(path) ? Completion(text: "/") : nil
        }
        var found = matches(word, folder: folder, home: home, commandFolders: commandFolders)
        // --file=name, or NAME=value.
        if found.isEmpty, word.quote == nil, let equals = word.value.lastIndex(of: "=") {
            let before = word.value.distance(from: word.value.startIndex, to: equals) + 1
            if before <= word.name { word.name -= before } else if let written = line[word.start...].lastIndex(of: "=") {
                (word.start, word.name, word.nameQuote) = (line.index(after: written), 0, nil)
            }
            word.value = String(word.value.dropFirst(before))
            (word.isCommand, word.foldersOnly) = (false, false)
            word.tilde = word.value.hasPrefix("~")
            if word.value == "~" { return Completion(text: "/") }
            found = matches(word, folder: folder, home: home, commandFolders: commandFolders)
        }
        guard let first = found.first else { return nil }

        let typed = String(word.value.dropFirst(word.name))
        let back = line[word.start...].utf16.count
        if found.count == 1 {
            var text = quoted(first.name, in: word)
            if first.folder { text += "/" } else {
                if let quote = word.nameQuote ?? word.quote { text.append(quote) }
                text += " "
            }
            return Completion(back: back, text: text)
        }
        let shared = found.dropFirst().reduce(first.name) { shared, match in
            String(zip(shared, match.name).prefix { $0 == $1 || $0.lowercased() == $1.lowercased() }.map(\.0))
        }
        if shared.count > typed.count { return Completion(back: back, text: quoted(shared, in: word)) }
        return Completion(choices: found.map { $0.name + ($0.folder ? "/" : "") })
    }

    // MARK: - Reading the line

    /// Commands that are given another command, and ones that only want folders.
    private static let givenCommands: Set<String> = ["sudo", "command", "exec", "time", "nohup", "xargs", "env", "which", "type", "man", "nice", "builtin",
                                                     "then", "do", "else", "if", "while", "until", "!", "{"]
    private static let givenFolders: Set<String> = ["cd", "pushd", "rmdir"]

    private static func last(in line: String, environment: [String: String]) -> Word {
        var word = Word(start: line.startIndex), open = false
        var command = "", index = line.startIndex

        /// Ends the word before `index`; the next one starts after it.
        func finish(next: String.Index, command isCommand: Bool? = nil) {
            if open, word.isCommand, isCommand == nil {
                let isAssignment = word.value.range(of: "^[A-Za-z_][A-Za-z0-9_]*=", options: .regularExpression) != nil
                let isOption = word.value.hasPrefix("-") && givenCommands.contains(command)
                if !isAssignment, !isOption {
                    command = word.value
                    word.isCommand = givenCommands.contains(command)
                }
            }
            if let isCommand {
                word.isCommand = isCommand
                if isCommand { command = "" }
            }
            word = Word(start: next, isCommand: word.isCommand, foldersOnly: givenFolders.contains(command) && !word.isCommand)
            open = false
        }

        while index < line.endIndex {
            let character = line[index], after = line.index(after: index)
            var literal: String? = String(character)
            var end = after, isValue = false
            if !open, character == "~" { word.tilde = true }
            switch (word.quote, character) {
            case ("'", "'"), ("\"", "\""):
                word.quote = nil
                literal = nil
            case ("'", _):
                break
            case (nil, "'"), (nil, "\""):
                word.quote = character
                open = true
                literal = nil
            case (_, "\\"):
                guard after < line.endIndex else {
                    // A backslash with nothing after it yet.
                    literal = nil
                    break
                }
                let next = line[after]
                end = line.index(after: after)
                literal = word.quote == nil || "\"\\$`".contains(next) ? String(next) : "\\" + String(next)
            case (_, "$"):
                let name = line[after...].prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
                if let value = environment[String(name)] {
                    literal = value
                    end = name.endIndex
                    isValue = true
                }
            case (nil, _) where character.isWhitespace && !character.isNewline:
                if open { finish(next: after) } else { word.start = after }
                index = after
                continue
            case (nil, _) where character.isNewline || "|&;(`".contains(character):
                finish(next: after, command: true)
                index = after
                continue
            case (nil, "<"), (nil, ">"):
                // The file's name comes next.
                finish(next: after)
                (word.isCommand, word.foldersOnly) = (false, false)
                index = after
                continue
            default:
                break
            }
            if let literal {
                open = true
                word.afterValue = isValue
                word.value += literal
                if character == "/" || isValue {
                    word.start = end
                    word.name = word.value.count
                    word.nameQuote = word.quote
                }
            }
            index = end
        }
        return word
    }

    // MARK: - What there is

    private static func matches(_ word: Word, folder: String, home: String, commandFolders: [String]) -> [Match] {
        let name = String(word.value.dropFirst(word.name)), path = String(word.value.prefix(word.name))
        let manager = FileManager.default
        if word.isCommand, path.isEmpty {
            guard !name.isEmpty else { return [] }
            var found = Set(builtIns.filter { $0.hasPrefix(name) })
            for folder in commandFolders {
                for item in (try? manager.contentsOfDirectory(atPath: folder)) ?? [] where item.hasPrefix(name) && !found.contains(item) && typable(item) {
                    let whole = folder + "/" + item
                    if manager.isExecutableFile(atPath: whole), !Folder.isFolder(whole) { found.insert(item) }
                }
            }
            return found.sorted().map { Match(name: $0) }
        }

        var place = path
        if word.tilde, place.hasPrefix("~/") { place = home + place.dropFirst(1) } else if !place.hasPrefix("/") { place = folder + place }
        if name == ".." { return [Match(name: "..", folder: true)] }
        let all = ((try? manager.contentsOfDirectory(atPath: place.isEmpty ? "/" : place)) ?? [])
            .filter { typable($0) && (!$0.hasPrefix(".") || name.hasPrefix(".")) }
        // As it's written if anything is, or else in any capitals.
        var names = all.filter { $0.hasPrefix(name) }
        if names.isEmpty { names = all.filter { $0.lowercased().hasPrefix(name.lowercased()) } }
        return names.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.compactMap { item in
            let whole = place + (place.hasSuffix("/") ? "" : "/") + item, isFolder = Folder.isFolder(whole)
            if word.foldersOnly || word.isCommand, !isFolder, word.foldersOnly || !manager.isExecutableFile(atPath: whole) { return nil }
            return Match(name: item, folder: isFolder)
        }
    }

    /// A name with a new line or the like in it can't be typed on one.
    private static func typable(_ name: String) -> Bool {
        !name.unicodeScalars.contains { $0.value < 32 || $0.value == 127 }
    }

    private static let builtIns = ["alias", "bg", "break", "builtin", "case", "cd", "command", "continue", "dirs", "disown", "echo", "eval", "exec", "exit",
                                   "export", "false", "fg", "for", "function", "hash", "history", "if", "jobs", "kill", "local", "popd", "printf", "pushd",
                                   "pwd", "read", "return", "set", "shift", "source", "test", "time", "trap", "true", "type", "typeset", "ulimit",
                                   "umask", "unalias", "unset", "until", "wait", "which", "while"]

    /// Where commands are. An app isn't told the PATH your shell ends up with, so this is
    /// its own, the Mac's list, and the usual places for Homebrew and the like.
    static func commandFolders(home: String, environment: [String: String]) -> [String] {
        var folders = (environment["PATH"] ?? "").split(separator: ":").map(String.init)
        let more = ((try? FileManager.default.contentsOfDirectory(atPath: "/etc/paths.d")) ?? []).sorted().map { "/etc/paths.d/" + $0 }
        for file in ["/etc/paths"] + more {
            folders += ((try? String(contentsOfFile: file, encoding: .utf8)) ?? "").split(whereSeparator: \.isNewline).map(String.init)
        }
        folders += ["/opt/homebrew/bin", "/opt/homebrew/sbin", "/usr/local/bin"]
        folders += ["/bin", "/.local/bin", "/.cargo/bin", "/go/bin"].map { home + $0 }
        var seen: Set<String> = []
        return folders.filter { $0.hasPrefix("/") && seen.insert($0).inserted }
    }

    // MARK: - Writing it back

    /// A name written so that the shell reads it as it is, in the quotes the word is in.
    private static func quoted(_ name: String, in word: Word) -> String {
        guard let quote = word.nameQuote ?? word.quote else {
            let plain = "_@%+:,./-"
            return name.map { $0.isLetter || $0.isNumber || plain.contains($0) || !$0.isASCII && !$0.isWhitespace ? String($0) : "\\\($0)" }.joined()
        }
        let inside = quote == "'" ? name.replacingOccurrences(of: "'", with: "'\\''")
            : name.map { "\"\\$`".contains($0) ? "\\\($0)" : String($0) }.joined()
        return (word.nameQuote == nil ? String(quote) : "") + inside
    }
}

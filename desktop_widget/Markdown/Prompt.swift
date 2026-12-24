// Prompt — works out what a line typed on the command line asks for. It's Tagline's
// language: Edit's commands, a sum, one of your own words, or else a line for the shell.
// Needs only Foundation, and does nothing itself, so it can be tested without a Mac.

import Foundation

enum Prompt {
    enum Request: Equatable {
        /// A script in Edit's language (see Sam).
        case edit(String)
        /// An address to go to, such as 27 or /regexp/.
        case go(String)
        case answer(String)
        case link(URL)
        /// A shell command; `pipe` is the <, | or > in front of it, if any.
        case shell(String, pipe: Character?, environment: [String: String])
        /// Open the file your words are in.
        case words
        case problem(String)
    }

    static func read(_ typed: String, selected: String, words: Words) -> Request? {
        let line = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let (first, rest) = split(line) else { return nil }
        switch words.meaning(of: first, typed: rest, taken: selected, builtIn: Words.builtIn.contains) {
        case .link(let url)?: return .link(url)
        case .problem(let problem)?: return .problem(problem)
        case .command(let command, let environment)?: return request(command, selected: selected, environment: environment)
        case nil: break
        }
        if let answer = Sum.answer(line) { return .answer("\(line) = \(answer)") }
        return request(line, selected: selected, environment: [:])
    }

    private static func request(_ line: String, selected: String, environment: [String: String]) -> Request? {
        guard let (first, rest) = split(line) else { return nil }
        if first == "Edit" { return rest.isEmpty ? .problem("Edit needs a command after it, as in Edit ,x/colour/c/color/") : .edit(rest) }
        if first == "Words" { return .words }
        if Words.builtIn.contains(first) { return .problem("\(first) is one of Tagline's commands; Markdown Editor doesn't have it") }
        if line.first == ":" { return .go(String(line.dropFirst())) }
        if line.allSatisfy({ $0.isASCII && $0.isNumber }) { return .go(line) }
        // These can't be the start of a shell command, so Edit can go without saying.
        if line.range(of: "^(,|[sxygv][0-9]*/)", options: .regularExpression) != nil { return .edit(line) }

        guard let pipe = line.first, "<|>".contains(pipe) else { return .shell(line, pipe: nil, environment: environment) }
        let command = line.dropFirst().trimmingCharacters(in: .whitespaces)
        if command.isEmpty { return .problem("\(pipe) needs a command after it") }
        if pipe != "<", selected.isEmpty {
            return .problem("Select some text for \(command) first, or use Edit ,\(pipe)\(command) for the whole document")
        }
        return .shell(command, pipe: pipe, environment: environment)
    }

    private static func split(_ line: String) -> (first: String, rest: String)? {
        guard let first = line.split(maxSplits: 1, whereSeparator: \.isWhitespace).first else { return nil }
        return (String(first), line.dropFirst(first.count).trimmingCharacters(in: .whitespaces))
    }
}

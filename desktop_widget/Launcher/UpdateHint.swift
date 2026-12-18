// UpdateHint — reads a failed update's log for the usual reasons it stops, and says each
// in plain words with what to do about it, and a command to copy where one is safe:
// the checkout left on another branch, uncommitted changes in the way, local commits,
// no network, a refused sign-in, or an app that didn't build. The update itself only
// fast-forwards and never changes the checkout to get past these.

import Foundation

struct UpdateHint: Equatable {
    var title: String
    var advice: String
    /// A Terminal command that clears the way, for the panel's Copy Command button.
    var command: String?

    init(title: String, advice: String, command: String? = nil) {
        self.title = title
        self.advice = advice
        self.command = command
    }

    /// The first hint that fits the log, or nil if it's none of the usual reasons.
    init?(log: String, folder: String) {
        let lines = log.components(separatedBy: "\n")
        let place = (folder as NSString).abbreviatingWithTildeInPath
        let git = "git -C '\(folder.replacingOccurrences(of: "'", with: "'\\''"))'"
        // Updater writes "Checkout: <folder>, on branch <name>" at the top of the log.
        let branch = lines.first { $0.hasPrefix("Checkout: ") }
            .flatMap { line in line.range(of: ", on branch ").map { String(line[$0.upperBound...]) } }

        func has(_ text: String) -> Bool { log.localizedCaseInsensitiveContains(text) }

        if has("There is no tracking information for the current branch") {
            if let branch, branch == "main" {
                self.init(title: "main isn't linked to GitHub",
                          advice: "The checkout in \(place) is on main, but its main doesn't track GitHub's, so there's nothing to pull from. Link it and update again.",
                          command: "\(git) branch --set-upstream-to=origin/main main")
            } else {
                let on = branch.map { $0.hasPrefix("(") ? "not on any branch" : "on the branch \($0)" } ?? "on another branch"
                self.init(title: "The checkout isn't on main",
                          advice: "The checkout in \(place) is \(on), which has nothing on GitHub to pull from. Update only pulls main: switch the checkout back to main and update again.",
                          command: "\(git) switch main")
            }
        } else if has("Your local changes to the following files would be overwritten") {
            let files = Self.listed(after: "Your local changes to the following files", in: lines)
            self.init(title: "Uncommitted changes are in the way",
                      advice: "The checkout in \(place) has changes that aren't committed\(Self.toFiles(files)), and the new code changes the same files. Commit or stash them, then update again. Stashing keeps them: git stash pop brings them back.",
                      command: "\(git) stash")
        } else if has("untracked working tree files would be") {
            let files = Self.listed(after: "untracked working tree files would be", in: lines)
            self.init(title: "Untracked files are in the way",
                      advice: "The checkout in \(place) has files git isn't tracking\(Self.toFiles(files)), and the new code adds files with the same names. Move them somewhere else, then update again.")
        } else if has("Not possible to fast-forward") || has("Diverging branches can't be fast-forwarded") {
            self.init(title: "The checkout has commits of its own",
                      advice: "\(branch.map { "\($0) in " } ?? "The branch in ")\(place) has commits that aren't on GitHub, so it can't simply move up to GitHub's. Push them, or move them to a branch of their own, then update again.")
        } else if has("Could not resolve host") || has("unable to access") || has("Connection timed out")
                    || has("Network is unreachable") || (has("Could not read from remote repository") && !has("Permission denied")) {
            self.init(title: "Couldn't reach GitHub",
                      advice: "The pull couldn't get through to GitHub. Check the network, then update again.")
        } else if has("Authentication failed") || has("Permission denied (publickey)") {
            self.init(title: "GitHub refused the sign-in",
                      advice: "git couldn't sign in to GitHub from \(place). Check its credentials with a git pull in Terminal, then update again.")
        } else if let error = lines.first(where: { $0.contains(": error: ") || $0.hasPrefix("error: ") }) {
            // swiftc's "path/File.swift:12:5: error: …", shortened to the file's name.
            var shown = error.trimmingCharacters(in: .whitespaces)
            if let slash = shown.range(of: "/", options: .backwards),
               let colon = shown.range(of: ": error: "), slash.upperBound < colon.lowerBound {
                shown = String(shown[slash.upperBound...])
            }
            self.init(title: "An app didn't build",
                      advice: "The code was pulled, but the build stopped at: \(shown)")
        } else {
            return nil
        }
    }

    /// git lists the files in its message on the lines that start with a tab after it.
    private static func listed(after heading: String, in lines: [String]) -> [String] {
        guard let start = lines.firstIndex(where: { $0.localizedCaseInsensitiveContains(heading) }) else { return [] }
        return lines[(start + 1)...]
            .prefix { $0.hasPrefix("\t") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func toFiles(_ files: [String]) -> String {
        switch files.count {
        case 0: ""
        case 1...3: ", to \(files.joined(separator: ", "))"
        default: ", to \(files.prefix(3).joined(separator: ", ")) and \(files.count - 3) more"
        }
    }
}

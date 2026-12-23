// Updater — Widget Bar's Update from GitHub: pulls the latest code into the checkout the
// apps were built from (build.sh writes its path into every Info.plist as SourceFolder),
// then runs build.sh --update, which rebuilds the installed apps whose code changed and
// installs any app in its table that isn't in ~/Applications yet.
// The work runs as a detached shell script writing to a log, since the update quits and
// reopens Widget Bar itself partway through. The script also keeps a status file, which
// UpdateProgress shows in a small panel: what it's doing, then what was updated or why it
// failed. If Widget Bar isn't running when the script ends, it posts a notification
// instead, and opens the log in TextEdit if anything failed.

import AppKit

@MainActor
enum Updater {
    static let log = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/Widget Bar Update.log")
    /// Holds the running script's process id, so a second update waits for the first.
    private static let pidFile = log.deletingPathExtension().appendingPathExtension("pid")

    static func confirmAndRun() {
        // After the menu that chose it has closed, and with the app forward so the alert
        // can be answered from the keyboard.
        DispatchQueue.main.async { MainActor.assumeIsolated { run() } }
    }

    private static func run() {
        NSApp.activate()
        guard let folder = Bundle.main.object(forInfoDictionaryKey: "SourceFolder") as? String,
              FileManager.default.fileExists(atPath: folder + "/.git"),
              FileManager.default.fileExists(atPath: folder + "/desktop_widget/build.sh")
        else {
            return tell("Widget Bar doesn't know where its code is",
                        "Build it once from a checkout of the repository with desktop_widget/build.sh, and it will remember that folder.")
        }
        if isRunning {
            return UpdateProgress.shared.show()
        }

        let alert = NSAlert()
        alert.messageText = "Update from GitHub?"
        alert.informativeText = """
            Pulls the latest code into \((folder as NSString).abbreviatingWithTildeInPath), then rebuilds \
            the apps whose code changed and installs any that aren't in ~/Applications yet, which \
            can take a minute or two. Rebuilt apps that are running \
            quit and reopen: Markdown Editor closes without saving, so save your work first.
            """
        alert.addButton(withTitle: "Update")
        alert.addButton(withTitle: "Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-c", script, "update", folder, log.path, pidFile.path,
                             UpdateProgress.statusFile.path]
        // Nothing tied to Widget Bar, so the script carries on when build.sh restarts it.
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? FileManager.default.removeItem(at: UpdateProgress.statusFile)
        do {
            try process.run()
            UpdateProgress.shared.begin()
        } catch {
            tell("The update couldn't start", error.localizedDescription)
        }
    }

    /// When the running update started: its pid file is made afresh by each one.
    static var startedAt: Date? {
        guard isRunning else { return nil }
        return (try? FileManager.default.attributesOfItem(atPath: pidFile.path))?[.creationDate] as? Date
    }

    static var isRunning: Bool {
        guard let text = try? String(contentsOf: pidFile, encoding: .utf8),
              let pid = pid_t(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        return kill(pid, 0) == 0
    }

    private static func tell(_ message: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.runModal()
    }

    /// $1 the checkout, $2 the log, $3 the pid file, $4 the status file. Only fast-forwards,
    /// so local commits or a diverged branch stop it with the reason in the log rather than
    /// a merge. The status file is a state (pulling, building, done, uptodate, failed), a
    /// line of detail, "done/total" while building, then any lines to list; build.sh writes
    /// the building steps itself, through UPDATE_STATUS. Each write replaces the file whole.
    private static let script = #"""
        cd "$1" || exit 1
        echo $$ > "$3"
        trap 'rm -f "$3"' EXIT
        export UPDATE_STATUS="$4"
        update_status() {
          print -rl -- "$@" > "$UPDATE_STATUS.tmp" && mv -f "$UPDATE_STATUS.tmp" "$UPDATE_STATUS"
        }
        notify() {
          osascript -e 'on run argv' -e 'display notification (item 1 of argv) with title "Widget Bar"' \
            -e 'end run' "$1"
        }
        update_status pulling "Pulling the latest code from GitHub…" ""
        before=$(git rev-parse HEAD)
        (
          echo "Update from GitHub, $(date)"
          echo "Checkout: $1, on branch ${$(git branch --show-current):-(none, detached HEAD)}"
          git pull --ff-only || exit 1
          if [[ $(git rev-parse HEAD) == $before ]]; then
            echo "Already up to date."
            exit 2
          fi
          git log --oneline $before..HEAD
          desktop_widget/build.sh --update --since=$before
        ) > "$2" 2>&1
        result=$?
        # pgrep -a, since Widget Bar is this script's parent unless it was restarted, and
        # pgrep skips its ancestors without it.
        case $result in
          0)
            added=(${(f)"$(sed -n 's/^New app: //p' "$2")"})
            savers=(${(f)"$(sed -n 's/^New screen saver: //p' "$2")"})
            rebuilt=(${(f)"$(sed -n 's/^Updated app: //p' "$2")"})
            unchanged=(${(f)"$(sed -n 's/^Unchanged app: //p' "$2")"})
            commits=(${(f)"$(git log --format=%s $before..HEAD)"})
            lines=()
            (( ${#added} )) && lines+=("New: ${(j:, :)added} (in ~/Applications, not opened)")
            (( ${#savers} )) && lines+=("New screen saver: ${(j:, :)savers} (choose it in System Settings)")
            (( ${#rebuilt} )) && lines+=("Rebuilt: ${(j:, :)rebuilt}")
            (( ${#added} + ${#savers} + ${#rebuilt} )) || lines+=("No app's code changed, so nothing was rebuilt.")
            (( ${#unchanged} == 1 && ${#added} + ${#savers} + ${#rebuilt} )) && lines+=("1 other app was already up to date.")
            (( ${#unchanged} > 1 && ${#added} + ${#savers} + ${#rebuilt} )) && lines+=("${#unchanged} other apps were already up to date.")
            lines+=("Changes:")
            for c in ${commits[1,8]}; do lines+=("• $c"); done
            (( ${#commits} > 8 )) && lines+=("• and $(( ${#commits} - 8 )) more")
            update_status done "Updated to $(git log -1 --format=%s)" "" $lines
            summary="Updated to $(git log -1 --format=%s)"
            (( ${#added} )) && summary+=". New: ${(j:, :)added}."
            (( ${#savers} )) && summary+=" New screen saver: ${(j:, :)savers}."
            pgrep -aqx WidgetBar || notify "$summary" ;;
          2)
            update_status uptodate "There was nothing new on GitHub, so nothing was rebuilt." ""
            pgrep -aqx WidgetBar || notify "Already up to date." ;;
          *)
            last=$(grep -v '^[[:space:]]*$' "$2" | tail -n 1)
            update_status failed "${last:-The update failed.}" "" "${(@f)$(grep -v '^[[:space:]]*$' "$2" | tail -n 8)}"
            pgrep -aqx WidgetBar || { notify "The update failed. The log has the details."; open -e "$2"; } ;;
        esac
        """#
}

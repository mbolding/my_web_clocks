// UpdateProgress — the small floating panel that follows Update from GitHub: pulling,
// which app is building (with a bar for how many are done, and the time so far), and then
// what was updated, that there was nothing new, or why it failed. Details opens the log
// as it's written, under the bar, and opens by itself when an update fails; a failure
// git or the build is known for gets a line saying what to do (UpdateHint).
// The update script writes its state to a status file beside the log, which this reads
// twice a second. Because the update quits and reopens Widget Bar partway through, the
// reopened copy picks the file up at launch and carries on showing it; closing the panel
// once the update has finished deletes the file. While the update runs, the menu bar
// icon turns into arrows.

import AppKit
import SwiftUI

/// What the update script last wrote: a state, a line saying what it's doing, "done/total"
/// while building, and any further lines (what was updated, or the end of the log).
struct UpdateStatus: Equatable {
    enum State: String { case starting, pulling, building, done, uptodate, failed }
    var state: State
    var detail: String
    var done = 0, total = 0
    var lines: [String] = []

    var isFinished: Bool { state == .done || state == .uptodate || state == .failed }

    init(state: State, detail: String) {
        self.state = state
        self.detail = detail
    }

    init?(text: String) {
        var rows = text.components(separatedBy: "\n")
        while rows.last?.isEmpty == true { rows.removeLast() }
        guard let first = rows.first, let state = State(rawValue: first) else { return nil }
        self.state = state
        detail = rows.count > 1 ? rows[1] : ""
        if rows.count > 2 {
            let parts = rows[2].split(separator: "/").compactMap { Int($0) }
            if parts.count == 2 { done = parts[0]; total = parts[1] }
        }
        lines = Array(rows.dropFirst(3))
    }
}

@MainActor
final class UpdateProgress: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = UpdateProgress()
    static let statusFile = Updater.log.deletingPathExtension().appendingPathExtension("status")

    @Published private(set) var status = UpdateStatus(state: .starting, detail: "Starting…")
    /// The end of the log, as the update writes it.
    @Published private(set) var logLines: [String] = []
    /// Why a failed update stopped, in plain words, if it's one of the usual reasons.
    @Published private(set) var hint: UpdateHint?
    /// Whether the live log shows. Remembered when chosen; a failure opens it for that once.
    @Published var showsLog = UserDefaults.standard.bool(forKey: "updateShowsLog") {
        didSet { refit() }
    }
    private(set) var startedAt = Date()
    private var logStamp: (UInt64, Date)?
    private var logNotBefore = Date.distantPast
    private var panel: NSPanel?
    private var timer: Timer?

    /// Called at launch: if an update is under way, or finished without being seen
    /// (it restarted this app on the way), show it again.
    func resume() {
        guard FileManager.default.fileExists(atPath: Self.statusFile.path) else { return }
        // Timed from when the script started, and its log shown whatever its age, since
        // it belongs to the update being resumed.
        startedAt = Updater.startedAt ?? Date()
        logNotBefore = .distantPast
        startPolling()
        poll()
        show()
    }

    /// Called once the update script has started (Updater clears the old file first).
    func begin() {
        status = UpdateStatus(state: .starting, detail: "Starting…")
        hint = nil
        logLines = []
        logStamp = nil
        logNotBefore = Date().addingTimeInterval(-2)
        showsLog = UserDefaults.standard.bool(forKey: "updateShowsLog")
        startedAt = Date()
        startPolling()
        show()
    }

    /// Brings the panel back, for Update from GitHub chosen while one is running.
    func show() {
        let panel = self.panel ?? makePanel()
        self.panel = panel
        fit(panel)
        panel.orderFrontRegardless()
    }

    // MARK: - Reading the status file

    private func startPolling() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.5, repeats: true) { _ in
            MainActor.assumeIsolated { UpdateProgress.shared.poll() }
        }
        RunLoop.main.add(timer, forMode: .common) // and while a menu is open
        self.timer = timer
        StatusMenu.shared.setUpdating(true)
    }

    private func stopPolling() {
        timer?.invalidate()
        timer = nil
        StatusMenu.shared.setUpdating(false)
    }

    private func poll() {
        var next = status
        if let text = try? String(contentsOf: Self.statusFile, encoding: .utf8),
           let read = UpdateStatus(text: text) {
            next = read
        }
        // The script has gone without saying how it ended: killed, or the Mac slept and
        // woke oddly. Give the starting state a few seconds before deciding that.
        if !next.isFinished && !Updater.isRunning && (next.state != .starting || startedLongAgo) {
            next = UpdateStatus(state: .failed, detail: "The update stopped before it finished.")
        }
        readLog()
        if next != status {
            let wasFinished = status.isFinished
            status = next
            if next.state == .failed {
                hint = UpdateHint(log: (try? String(contentsOf: Updater.log, encoding: .utf8)) ?? "",
                                  folder: Bundle.main.object(forInfoDictionaryKey: "SourceFolder") as? String ?? "")
                showsLog = true
            }
            refit()
            if next.isFinished && !wasFinished {
                // Bring it back if it was hidden, so the end is never missed.
                show()
                NSSound(named: next.state == .failed ? "Basso" : "Glass")?.play()
            }
        }
        if status.isFinished { stopPolling() }
    }

    private var startedLongAgo: Bool { Date().timeIntervalSince(startedAt) > 5 }

    /// Rereads the log when it has changed. A log older than this update is the last one's,
    /// still there until the script starts writing, so it isn't shown.
    private func readLog() {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: Updater.log.path),
              let size = attributes[.size] as? UInt64,
              let modified = attributes[.modificationDate] as? Date else { return }
        if let stamp = logStamp, stamp == (size, modified) { return }
        guard modified >= logNotBefore,
              let data = try? Data(contentsOf: Updater.log) else { return }
        logStamp = (size, modified)
        var lines = String(decoding: data.suffix(100_000), as: UTF8.self)
            .components(separatedBy: "\n")
            // A line rewritten with carriage returns (a progress count) shows its last state.
            .map { $0.components(separatedBy: "\r").last(where: { !$0.isEmpty }) ?? "" }
        while lines.last?.isEmpty == true { lines.removeLast() }
        logLines = Array(lines.suffix(500))
    }

    // MARK: - Buttons

    func showLog() {
        NSWorkspace.shared.open(Updater.log)
    }

    func toggleLog() {
        showsLog.toggle()
        UserDefaults.standard.set(showsLog, forKey: "updateShowsLog")
    }

    func copyCommand() {
        guard let command = hint?.command else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
    }

    /// Close once finished: the result has been seen, so forget it. While it runs, this
    /// only hides the panel; it comes back when the update ends.
    func close() {
        panel?.orderOut(nil)
        if status.isFinished {
            try? FileManager.default.removeItem(at: Self.statusFile)
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        close()
        return false
    }

    // MARK: - The panel

    private func makePanel() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 340, height: 120),
                            styleMask: [.titled, .closable, .utilityWindow, .hudWindow, .nonactivatingPanel],
                            backing: .buffered, defer: false)
        panel.title = "Widget Bar Update"
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false // Widget Bar is rarely the active app
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: UpdateProgressView(model: self))
        return panel
    }

    /// Fits the panel once SwiftUI has redrawn it for the change just made.
    private func refit() {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                if let panel = self.panel { self.fit(panel) }
            }
        }
    }

    /// Sizes the panel to its content and keeps it in the top right-hand corner, under
    /// the menu bar, where the menu bar item it came from is.
    private func fit(_ panel: NSPanel) {
        guard let content = panel.contentView else { return }
        content.layoutSubtreeIfNeeded()
        let size = content.fittingSize
        var frame = panel.frameRect(forContentRect: NSRect(origin: .zero, size: size))
        let screen = (panel.screen ?? NSScreen.main)?.visibleFrame ?? .zero
        frame.origin = NSPoint(x: screen.maxX - frame.width - 12, y: screen.maxY - frame.height - 12)
        panel.setFrame(frame, display: true)
    }
}

struct UpdateProgressView: View {
    @ObservedObject var model: UpdateProgress

    private var status: UpdateStatus { model.status }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                symbol.frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(title).font(.headline)
                        Spacer(minLength: 8)
                        if !status.isFinished { elapsed }
                    }
                    if model.hint == nil {
                        Text(status.detail)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            if status.state == .building && status.total > 0 {
                ProgressView(value: Double(status.done), total: Double(status.total))
            } else if !status.isFinished {
                ProgressView().progressViewStyle(.linear)
            }
            if let hint = model.hint { hintBox(hint) }
            // The end of the log already shows in the live log, so a failure lists it only
            // when that's closed.
            if !status.lines.isEmpty && !(status.state == .failed && model.showsLog) {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(Array(status.lines.prefix(14).enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(status.state == .failed ? Font.system(.caption, design: .monospaced) : Font.callout)
                            .lineLimit(status.state == .failed ? 2 : 4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .textSelection(.enabled)
            }
            if model.showsLog { liveLog }
            HStack {
                Button { model.toggleLog() } label: {
                    Label("Details", systemImage: model.showsLog ? "chevron.down" : "chevron.right")
                }
                .buttonStyle(.borderless)
                .help(model.showsLog ? "Hide the log" : "Show the log as it's written")
                Button("Open Log") { model.showLog() }
                Spacer()
                Button(status.isFinished ? "Close" : "Hide") { model.close() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .frame(width: model.showsLog ? 500 : 340, alignment: .leading)
    }

    /// Minutes and seconds since the update started, so a long build visibly isn't stuck.
    private var elapsed: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let seconds = max(0, Int(context.date.timeIntervalSince(model.startedAt)))
            Text(String(format: "%d:%02d", seconds / 60, seconds % 60))
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func hintBox(_ hint: UpdateHint) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(hint.title).font(.callout.weight(.semibold))
            Text(hint.advice)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            if let command = hint.command {
                HStack(spacing: 8) {
                    Text(command)
                        .font(.system(.caption, design: .monospaced))
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                    Spacer(minLength: 4)
                    Button("Copy Command") { model.copyCommand() }
                        .controlSize(.small)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.yellow.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
    }

    /// The log as it's written, kept scrolled to the newest line.
    private var liveLog: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 1) {
                    if model.logLines.isEmpty {
                        Text("Waiting for the log…").foregroundStyle(.secondary)
                    }
                    ForEach(Array(model.logLines.enumerated()), id: \.offset) { index, line in
                        Text(line.isEmpty ? " " : line)
                            .foregroundStyle(colour(of: line))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .id(index)
                    }
                }
                .font(.system(size: 10.5, design: .monospaced))
                .textSelection(.enabled)
                .padding(8)
            }
            .frame(height: 240)
            .background(Color.black.opacity(0.3), in: RoundedRectangle(cornerRadius: 6))
            .onAppear { scrollToEnd(proxy) }
            .onChange(of: model.logLines) { scrollToEnd(proxy) }
        }
    }

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        guard !model.logLines.isEmpty else { return }
        proxy.scrollTo(model.logLines.count - 1, anchor: .bottom)
    }

    private func colour(of line: String) -> Color {
        let lower = line.lowercased()
        if lower.contains("error") || lower.hasPrefix("fatal:") || lower.contains("aborting") { return .red }
        if lower.contains("warning:") || lower.hasPrefix("hint:") { return .orange }
        if line.hasPrefix("Updated app: ") || line.hasPrefix("New app: ") || line.hasPrefix("Installed to ") { return .green }
        return .primary
    }

    private var title: String {
        switch status.state {
        case .starting, .pulling: "Updating from GitHub"
        case .building: status.total > 0 ? "Updating apps, \(status.done) of \(status.total) done" : "Updating apps"
        case .done: "Update finished"
        case .uptodate: "Already up to date"
        case .failed: "Update failed"
        }
    }

    @ViewBuilder private var symbol: some View {
        switch status.state {
        case .starting, .pulling, .building:
            ProgressView().controlSize(.small)
        case .done:
            Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.green)
        case .uptodate:
            Image(systemName: "checkmark.circle").font(.title2).foregroundStyle(.secondary)
        case .failed:
            Image(systemName: "exclamationmark.triangle.fill").font(.title2).foregroundStyle(.yellow)
        }
    }
}

// UpdateProgress — the small floating panel that follows Update from GitHub: pulling,
// which app is building (with a bar for how many are done), and then what was updated,
// that there was nothing new, or why it failed, with a button for the log.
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
    private var panel: NSPanel?
    private var timer: Timer?

    /// Called at launch: if an update is under way, or finished without being seen
    /// (it restarted this app on the way), show it again.
    func resume() {
        guard FileManager.default.fileExists(atPath: Self.statusFile.path) else { return }
        startedAt = Date()
        startPolling()
        poll()
        show()
    }

    /// Called once the update script has started (Updater clears the old file first).
    func begin() {
        status = UpdateStatus(state: .starting, detail: "Starting…")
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
        if next != status {
            let wasFinished = status.isFinished
            status = next
            if let panel { fit(panel) }
            if next.isFinished && !wasFinished {
                // Bring it back if it was hidden, so the end is never missed.
                show()
                NSSound(named: next.state == .failed ? "Basso" : "Glass")?.play()
            }
        }
        if status.isFinished { stopPolling() }
    }

    private var startedAt = Date()
    private var startedLongAgo: Bool { Date().timeIntervalSince(startedAt) > 5 }

    // MARK: - Buttons

    func showLog() {
        NSWorkspace.shared.open(Updater.log)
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
                    Text(title).font(.headline)
                    Text(status.detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if status.state == .building && status.total > 0 {
                ProgressView(value: Double(status.done), total: Double(status.total))
            } else if !status.isFinished {
                ProgressView().progressViewStyle(.linear)
            }
            if !status.lines.isEmpty {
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
            HStack {
                Button("Show Log") { model.showLog() }
                Spacer()
                Button(status.isFinished ? "Close" : "Hide") { model.close() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .frame(width: 340, alignment: .leading)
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

// Gopher Browser — a browser for gopherspace, the menus-and-text internet of 1991 that SDF
// and others still run, for Gemini, its TLS successor, and Spartan, Gemini's plain-TCP cousin,
// for finger, and for the anonymous FTP archives, as a native app since a web page can't open
// the raw connections they need. Telnet links open in Terminal. Start pages for Gemini and FTP
// are built in. An ordinary Mac app like Map Browser, with windows, a menu bar and a Dock icon,
// and the handler for gopher://, gemini://, spartan://, finger:// and ftp:// links anywhere on
// the Mac.

import SwiftUI
import AppKit

/// The app, unless it was started in Terminal as `GopherBrowser --telnet host port`, which is
/// how telnet links run a session on a Mac without telnet.
@main
enum Main {
    static func main() {
        let arguments = CommandLine.arguments
        if arguments.count == 4, arguments[1] == "--telnet", let port = Int(arguments[3]) {
            TelnetSession.run(host: arguments[2], port: port)
        }
        GopherBrowserApp.main()
    }
}

struct GopherBrowserApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup(for: Opening.self) { $opening in
            BrowserWindow(opening: $opening)
        }
        .defaultSize(width: 960, height: 760)
        .commands {
            TextEditingCommands()
            GopherCommands()
        }

        Window("Bookmarks", id: "bookmarks") {
            BookmarksEditor()
        }
        .defaultSize(width: 520, height: 420)
    }
}

/// gopher://, gemini://, spartan://, finger:// and ftp:// links clicked in other apps arrive as a Get URL event. It's taken before
/// SwiftUI sees it, so each opens one window of this app's own.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(getURL(_:reply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass),
                                                     andEventID: AEEventID(kAEGetURL))
    }

    @objc private func getURL(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let url = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue else { return }
        MainActor.assumeIsolated { Inbox.shared.open(url) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated { Inbox.shared.finishLaunching() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

/// Makes this app the default for its schemes, for the ones another app (Finder, for ftp://)
/// has. Already-default schemes are skipped, so macOS only asks about the ones that change.
enum DefaultHandler {
    static let schemes = ["gopher", "gemini", "spartan", "finger", "ftp"]

    @MainActor static func claim() {
        let workspace = NSWorkspace.shared
        let me = Bundle.main.bundleURL.resolvingSymlinksInPath()
        let others = schemes.filter { scheme in
            let current = URL(string: scheme + "://example.org/").flatMap { workspace.urlForApplication(toOpen: $0) }
            return current?.resolvingSymlinksInPath() != me
        }
        guard !others.isEmpty else {
            report("Gopher Browser already opens gopher://, gemini://, spartan://, finger:// and ftp:// links.")
            return
        }
        Task { @MainActor in
            var failed: [String] = []
            for scheme in others {
                do {
                    try await workspace.setDefaultApplication(at: me, toOpenURLsWithScheme: scheme)
                } catch {
                    failed.append(scheme + "://")
                }
            }
            if !failed.isEmpty {
                report("Links weren't changed for " + failed.joined(separator: ", ") + ".")
            }
        }
    }

    @MainActor private static func report(_ text: String) {
        let alert = NSAlert()
        alert.messageText = text
        alert.runModal()
    }
}

struct GopherCommands: Commands {
    /// Goes there in the front window, or opens a window for it.
    private func go(_ url: String) {
        if let model { model.go(url) } else { openWindow(value: Opening(url: url)) }
    }

    @FocusedObject private var model: BrowserModel?
    @ObservedObject private var bookmarks = Bookmarks.shared
    @ObservedObject private var history = History.shared
    @AppStorage("fontSize") private var fontSize = 13.0
    @AppStorage("home") private var home = BrowserModel.defaultHome
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        let _ = Inbox.shared.openWindow = openWindow

        // Declaring the schemes makes this a handler but not the default one, and Finder
        // already is for ftp://, so a link clicked elsewhere would go there. This asks Launch
        // Services to make it the default for all of them; macOS confirms each change.
        CommandGroup(after: .appSettings) {
            Button("Open Gopher, Gemini and FTP Links Here") { DefaultHandler.claim() }
        }

        CommandGroup(after: .newItem) {
            Button("Open Location…") { model?.editAddress() }
                .keyboardShortcut("l", modifiers: .command)
                .disabled(model == nil)
        }

        CommandGroup(after: .saveItem) {
            Button("Save Page As…") { model?.save() }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(!(model?.canSave ?? false))
        }

        CommandGroup(after: .pasteboard) {
            Divider()
            Button("Copy Link to This Page") { model?.copyLink() }
                .keyboardShortcut("c", modifiers: [.command, .option])
                .disabled(model?.url == nil)
        }

        CommandGroup(before: .toolbar) {
            Button("Reload Page") { model?.reload() }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(model?.url == nil)
            Button("Stop") { model?.stop() }
                .keyboardShortcut(".", modifiers: .command)
                .disabled(!(model?.loading ?? false))
            Divider()
            Button("Bigger Text") { fontSize = min(fontSize + 1, 32) }
                .keyboardShortcut("=", modifiers: .command)
            Button("Smaller Text") { fontSize = max(fontSize - 1, 9) }
                .keyboardShortcut("-", modifiers: .command)
            Button("Actual Size") { fontSize = 13 }
                .keyboardShortcut("0", modifiers: .command)
            Divider()
        }

        CommandMenu("Go") {
            Button("Back") { model?.goBack() }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(!(model?.canGoBack ?? false))
            Button("Forward") { model?.goForward() }
                .keyboardShortcut("]", modifiers: .command)
                .disabled(!(model?.canGoForward ?? false))
            Button("Home") { model?.goHome() }
                .keyboardShortcut("h", modifiers: [.command, .shift])
                .disabled(model == nil)
            Button("Set This Page as Home") { if let url = model?.url { home = url } }
                .disabled(model?.url == nil || model?.url == home)
            Button("Enclosing Folder") { model?.goUp() }
                .keyboardShortcut(.upArrow, modifiers: .command)
                .disabled(model?.ftpParent == nil)
            Divider()
            Button("Gemini Start Page") { go("about:gemini") }
            Button("FTP Start Page") { go("about:ftp") }
            Divider()
            Section("Recently Visited") {
                ForEach(history.recent.prefix(15)) { visit in
                    Button(visit.title) { model?.go(visit.url) }
                        .disabled(model == nil)
                }
            }
            Divider()
            Button("Clear History") { history.clear() }
                .disabled(history.recent.isEmpty)
        }

        CommandMenu("Bookmarks") {
            Button(bookmarks.contains(model?.url) ? "Remove Bookmark" : "Bookmark This Page") {
                bookmarks.toggle(model?.url, title: model?.title ?? "")
            }
            .keyboardShortcut("d", modifiers: .command)
            .disabled(model?.url == nil)
            Button("Edit Bookmarks…") { openWindow(id: "bookmarks") }
                .keyboardShortcut("b", modifiers: [.command, .option])
            if !bookmarks.all.isEmpty { Divider() }
            ForEach(bookmarks.all) { visit in
                Button(visit.title) {
                    if let model {
                        model.go(visit.url)
                    } else {
                        openWindow(value: Opening(url: visit.url))
                    }
                }
            }
        }

        CommandGroup(replacing: .help) {
            Link("The Gopher Protocol (RFC 1436)", destination: URL(string: "https://www.rfc-editor.org/rfc/rfc1436")!)
            Link("The Gemini Protocol", destination: URL(string: "https://geminiprotocol.net")!)
            // Spartan's specification is served over Spartan, so it opens here.
            Button("The Spartan Protocol") { openWindow(value: Opening(url: "spartan://spartan.mozz.us/")) }
            Link("The Finger Protocol (RFC 1288)", destination: URL(string: "https://www.rfc-editor.org/rfc/rfc1288")!)
            Link("The File Transfer Protocol (RFC 959)", destination: URL(string: "https://www.rfc-editor.org/rfc/rfc959")!)
            Link("SDF Public Access UNIX System", destination: URL(string: "https://sdf.org")!)
        }
    }
}

// Rushlight — a tiny dungeon for an Xbox controller, or most others, or the keyboard. Carry
// a light down five cellars, kindling braziers as you go, to the cold hearth at the bottom.
// An ordinary Mac app with a window, a menu bar and a Dock icon, rather than one of the
// floating widgets.

import SwiftUI
import AppKit

@main
struct RushlightApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var delve = Delve()

    var body: some Scene {
        Window("Rushlight", id: "game") {
            RushlightWindow(delve: delve)
        }
        .defaultSize(width: 1000, height: 655)
        .commands {
            CommandMenu("Game") {
                Button("New Game") { delve.newGame() }
                    .keyboardShortcut("n", modifiers: .command)
                Button(delve.phase == .paused ? "Carry On" : "Pause") { delve.togglePause() }
                    .keyboardShortcut("p", modifiers: .command)
                    .disabled(delve.phase != .playing && delve.phase != .paused)
                Divider()
                Toggle("Sound", isOn: Binding(get: { !delve.muted }, set: { delve.muted = !$0 }))
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                Toggle("Rumble", isOn: Binding(get: { !delve.still }, set: { delve.still = !$0 }))
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

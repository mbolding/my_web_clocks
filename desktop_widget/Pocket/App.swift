// Pocket Change — a pocket arcade: five games of a minute each, for a D-pad and one button, so
// that even a controller as small as an 8BitDo Zero 2 can play them all. An ordinary Mac app
// with a window, a menu bar and a Dock icon, rather than one of the floating widgets.

import SwiftUI
import AppKit

@main
struct PocketChangeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var cabinet = Cabinet()

    var body: some Scene {
        Window("Pocket Change", id: "game") {
            CabinetView(cabinet: cabinet)
        }
        .defaultSize(width: 960, height: 668)
        .commands {
            CommandMenu("Game") {
                ForEach(Kind.allCases, id: \.self) { kind in
                    Button(kind.name.capitalized) { cabinet.game.start(kind) }
                        .keyboardShortcut(KeyEquivalent(Character("\(kind.rawValue + 1)")), modifiers: .command)
                }
                Button("The Round, All Five") { cabinet.game.startRound() }
                    .keyboardShortcut("6", modifiers: .command)
                Divider()
                Button("Start Again") { cabinet.game.again() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Pause or Carry On") { cabinet.game.togglePause() }
                    .keyboardShortcut("p", modifiers: .command)
                Button("Back to the Menu") { cabinet.game.menu() }
                    .keyboardShortcut("t", modifiers: .command)
                Divider()
                Toggle("Music", isOn: $cabinet.music)
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                Toggle("Sound Effects", isOn: $cabinet.effects)
                Toggle("Rumble", isOn: $cabinet.rumble)
                Toggle("Handheld Screen", isOn: $cabinet.tube)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

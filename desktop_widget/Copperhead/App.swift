// Copperhead — a sideways space shooter in the manner of a 1990s demo, made for a controller
// with a good D-pad, such as an 8BitDo Pro 2, and playable on most others or the keyboard.
// An ordinary Mac app with a window, a menu bar and a Dock icon, rather than one of the
// floating widgets.

import SwiftUI
import AppKit

@main
struct CopperheadApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var cabinet = Cabinet()

    var body: some Scene {
        Window("Copperhead", id: "game") {
            CabinetView(cabinet: cabinet)
        }
        .defaultSize(width: 1152, height: 676)
        .commands {
            CommandMenu("Game") {
                Button("New Game") { cabinet.game.start() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Pause or Carry On") { cabinet.game.togglePause() }
                    .keyboardShortcut("p", modifiers: .command)
                Button("Back to the Title") { cabinet.game.giveUp() }
                    .keyboardShortcut("t", modifiers: .command)
                Divider()
                Menu("Start at Stage") {
                    ForEach(Stage.all.indices, id: \.self) { i in
                        Button("\(i + 1). \(Stage.all[i].name.capitalized)") { cabinet.game.start(stage: i) }
                    }
                }
                Button("Skip to the Boss") { cabinet.game.skipToBoss() }
                    .keyboardShortcut("b", modifiers: .command)
                Divider()
                Toggle("Music", isOn: $cabinet.music)
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                Toggle("Sound Effects", isOn: $cabinet.effects)
                Toggle("Rumble", isOn: $cabinet.rumble)
                Toggle("Old Monitor", isOn: $cabinet.tube)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

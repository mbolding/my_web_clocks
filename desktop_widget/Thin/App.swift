// Thin Air — a space fighter game from the cockpit: dogfights with raiders over a blue world, in the
// rings of a giant, round a mail boat, against a carrier and at the edge of a hole in space. Made
// for a controller with two sticks, such as an 8BitDo Pro 2 or an Xbox pad, and playable with a
// D-pad or the keyboard. An ordinary Mac app with a window, a menu bar and a Dock icon, rather
// than one of the floating widgets.

import SwiftUI
import AppKit

@main
struct ThinAirApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var cabinet = Cabinet()

    var body: some Scene {
        Window("Thin Air", id: "game") {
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
                Menu("Start at Mission") {
                    ForEach(Mission.all.indices, id: \.self) { i in
                        Button("\(i + 1). \(Mission.all[i].name.capitalized)") { cabinet.game.start(mission: i) }
                    }
                }
                Button("Skip to the Last Group") { cabinet.game.skip() }
                    .keyboardShortcut("b", modifiers: .command)
                Divider()
                Toggle("Push Up to Dive", isOn: Binding(get: { cabinet.game.flipped }, set: { cabinet.game.flipped = $0 }))
                Divider()
                Toggle("Music", isOn: $cabinet.music)
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                Toggle("Engines", isOn: $cabinet.engine)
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

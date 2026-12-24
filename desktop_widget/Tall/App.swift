// Tall Order — walkers and tanks, from the cockpit of either, over ground that shells dig up and
// through towns that fall down. It shares its ground and drawing with Hull Down. Made for a
// controller with two sticks, such as an 8BitDo Pro 2 or an Xbox pad, and playable with one stick,
// a D-pad or the keyboard. An ordinary Mac app with a window, a menu bar and a Dock icon, rather
// than one of the floating widgets.

import SwiftUI
import AppKit

@main
struct TallOrderApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var cabinet = Cabinet()

    var body: some Scene {
        Window("Tall Order", id: "game") {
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
                Menu("Start at Field") {
                    ForEach(Field.all.indices, id: \.self) { i in
                        Button("\(i + 1). \(Field.all[i].name.capitalized)") { cabinet.game.start(field: i) }
                    }
                }
                Button("Skip to the Last Group") { cabinet.game.skip() }
                    .keyboardShortcut("b", modifiers: .command)
                Divider()
                Toggle("Push Up to Look Down", isOn: Binding(get: { cabinet.game.flipped }, set: { cabinet.game.flipped = $0 }))
                Divider()
                Toggle("Music", isOn: $cabinet.music)
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                Toggle("Engine", isOn: $cabinet.engine)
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

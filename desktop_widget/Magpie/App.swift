// Magpie — a small game for a small controller. You're a magpie stealing shiny things from a
// garden at night, with owls about, played with a D-pad and two buttons or the keyboard. An
// ordinary Mac app with a window, a menu bar and a Dock icon, rather than one of the
// floating widgets.

import SwiftUI
import AppKit

@main
struct MagpieApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var flight = Flight()

    var body: some Scene {
        Window("Magpie", id: "game") {
            MagpieWindow(flight: flight)
        }
        .defaultSize(width: 960, height: 710)
        .commands {
            CommandMenu("Game") {
                Button("New Game") { flight.newGame() }
                    .keyboardShortcut("n", modifiers: .command)
                Button(flight.phase == .paused ? "Carry On" : "Pause") { flight.togglePause() }
                    .keyboardShortcut("p", modifiers: .command)
                    .disabled(flight.phase != .playing && flight.phase != .paused)
                Divider()
                Toggle("Sound", isOn: Binding(get: { !flight.muted }, set: { flight.muted = !$0 }))
                    .keyboardShortcut("m", modifiers: [.command, .shift])
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

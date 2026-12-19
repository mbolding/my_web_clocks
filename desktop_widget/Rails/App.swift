// Cat on the Rails — a cozy trip round the world with your cat, by train and plane, tasting
// the food and drink in every city and filling a journal with stickers, dishes, glasses and
// cat friends. Nothing to lose and no hurry. Played with the mouse, or the keyboard or a game
// controller. An ordinary Mac app with a window, a menu bar and a Dock icon.

import SwiftUI
import AppKit

@main
struct RailsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var trip = Trip()

    var body: some Scene {
        Window("Cat on the Rails", id: "trip") {
            RailsWindow(trip: trip)
        }
        .defaultSize(width: 1100, height: 704)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Trip…") { confirmNewTrip() }
                    .keyboardShortcut("n", modifiers: .command)
            }
            CommandMenu("Trip") {
                Button("Journal") { trip.showJournal.toggle() }
                    .keyboardShortcut("j", modifiers: .command)
                Button("World Map") { trip.showJournal = false; if trip.journey == nil, trip.saved.started { trip.screen = .map } }
                    .keyboardShortcut("m", modifiers: .command)
                Button("Where's It From? Quiz") { trip.startQuiz() }
                    .keyboardShortcut("k", modifiers: .command)
                Button("Change Cat…") { trip.changeCat() }
                Divider()
                Toggle("Sound", isOn: Binding(get: { !trip.muted }, set: { trip.muted = !$0 }))
                    .keyboardShortcut("m", modifiers: [.command, .shift])
            }
        }
    }

    private func confirmNewTrip() {
        let alert = NSAlert()
        alert.messageText = "Start a new trip?"
        alert.informativeText = "The journal will be emptied and your cat will start again in London."
        alert.addButton(withTitle: "New Trip")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn { trip.newTrip() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

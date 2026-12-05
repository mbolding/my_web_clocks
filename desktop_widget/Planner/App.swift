// Planner — a way of looking at your calendars: the week at a glance, a day as a timeline beside
// its events written out, the month and the year as small multiples, in ink on paper. A Mac
// take on PixelCal for Android, and an ordinary app with a window, a menu bar and a Dock icon,
// unlike Month Calendar, the small floating widget. It reads the calendars Calendar already
// syncs (iCloud, Google, Exchange) and never changes them.

import SwiftUI
import AppKit

@main
struct PlannerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Planner", id: "main") {
            PlannerWindow()
                .environmentObject(Planner.shared)
                .environmentObject(Store.shared)
        }
        .defaultSize(width: 1180, height: 780)
        .commands {
            SidebarCommands()
            PlannerCommands()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct PlannerCommands: Commands {
    @ObservedObject private var planner = Planner.shared

    var body: some Commands {
        CommandGroup(replacing: .newItem) {}

        CommandGroup(before: .sidebar) {
            ForEach(Array(Mode.allCases.enumerated()), id: \.element) { i, mode in
                Toggle(mode.name, isOn: Binding(get: { planner.mode == mode }, set: { _ in planner.mode = mode }))
                    .keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
            }
            Divider()
            Button("Refresh") { Store.shared.refresh() }
                .keyboardShortcut("r", modifiers: .command)
            Divider()
        }

        CommandMenu("Go") {
            Button("Previous \(planner.unitName)") { planner.step(-1) }
                .keyboardShortcut(.leftArrow, modifiers: .command)
            Button("Next \(planner.unitName)") { planner.step(1) }
                .keyboardShortcut(.rightArrow, modifiers: .command)
            Button("Today") { planner.today() }
                .keyboardShortcut("t", modifiers: .command)
            Divider()
            Button("Back") { planner.back() }
                .keyboardShortcut("[", modifiers: .command)
                .disabled(planner.history.isEmpty)
            Divider()
            Button("Open Calendar") {
                NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Calendar.app"))
            }
        }
    }
}

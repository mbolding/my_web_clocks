// Step — one step to undo for a change that no click or key asked for, such as a script's.

import AppKit

extension UndoManager {
    /// Makes a change a step of its own. The undo manager ends its steps only when an event
    /// comes, so left to itself it would run several of these together.
    @MainActor func step(_ change: () -> Void) {
        guard groupsByEvent else { return change() }
        while groupingLevel > 0 { endUndoGrouping() }
        groupsByEvent = false
        beginUndoGrouping()
        change()
        if groupingLevel > 0 { endUndoGrouping() }
        groupsByEvent = true
        // It may think it still has a step open for the last event, so give it a new one.
        if let event = NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0,
                                          context: nil, subtype: 0, data1: 0, data2: 0) {
            NSApp.postEvent(event, atStart: true)
        }
    }
}

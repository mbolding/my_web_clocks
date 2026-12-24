// Pads — the game controller and the keyboard, read the same way. Every face button, shoulder
// and trigger is the one button the games need, so it doesn't matter which one a pad calls A.

import AppKit
import GameController

final class Pads: ObservableObject {
    /// The connected controller's name, or nil with none.
    @Published private(set) var name: String?
    let rumble = Rumble()
    var onDisconnect: () -> Void = {}

    private static let buttons = [GCInputButtonA, GCInputButtonB, GCInputButtonX, GCInputButtonY,
                                  GCInputLeftShoulder, GCInputRightShoulder, GCInputLeftTrigger, GCInputRightTrigger]
    private var controller: GCController?
    private var keys = Set<UInt16>()
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []

    init() {
        let center = NotificationCenter.default
        for note in [Notification.Name.GCControllerDidConnect, .GCControllerDidDisconnect,
                     .GCControllerDidBecomeCurrent] {
            observers.append(center.addObserver(forName: note, object: nil, queue: .main) { [weak self] _ in
                self?.choose()
            })
        }
        observers.append(center.addObserver(forName: NSApplication.didResignActiveNotification,
                                            object: nil, queue: .main) { [weak self] _ in
            self?.keys = []
        })
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self else { return event }
            return self.key(event) ? nil : event
        }
        choose()
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
        if let monitor { NSEvent.removeMonitor(monitor) }
    }

    private func choose() {
        let all = GCController.controllers(), had = controller
        controller = all.first { $0 === GCController.current } ?? all.first
        guard controller !== had else { return }
        // macOS would otherwise keep these for itself, for screenshots and the like.
        for input in [GCInputButtonMenu, GCInputButtonOptions] {
            controller?.physicalInputProfile.buttons[input]?.preferredSystemGestureState = .disabled
        }
        name = controller.map { $0.vendorName ?? $0.productCategory }
        rumble.attach(controller)
        if had != nil { onDisconnect() }
    }

    // MARK: Keyboard

    private enum Key {
        static let left: Set<UInt16> = [123, 0], right: Set<UInt16> = [124, 2]
        static let down: Set<UInt16> = [125, 1], up: Set<UInt16> = [126, 13]
        static let button: Set<UInt16> = [49, 6, 7, 36], start: Set<UInt16> = [35], back: Set<UInt16> = [53]
        static let all = [left, right, down, up, button, start, back].reduce(into: Set<UInt16>()) { $0.formUnion($1) }
    }

    /// Notes one of the game's keys going down or up, and says whether it was one.
    private func key(_ event: NSEvent) -> Bool {
        guard Key.all.contains(event.keyCode) else { return false }
        if event.type == .keyUp {
            keys.remove(event.keyCode)
            return true
        }
        guard event.modifierFlags.isDisjoint(with: [.command, .control, .option]) else { return false }
        keys.insert(event.keyCode)
        return true
    }

    // MARK: Reading

    /// What's held right now, from the controller and the keyboard together.
    func read() -> Held {
        var now = Held()
        if let pad = controller?.physicalInputProfile {
            func down(_ input: String) -> Bool { pad.buttons[input]?.isPressed ?? false }
            for name in [GCInputLeftThumbstick, GCInputDirectionPad] {
                guard let way = pad.dpads[name] else { continue }
                if abs(way.xAxis.value) > 0.45 { now.x = way.xAxis.value > 0 ? 1 : -1 }
                if abs(way.yAxis.value) > 0.45 { now.y = way.yAxis.value > 0 ? -1 : 1 }
            }
            now.button = Pads.buttons.contains(where: down)
            now.start = down(GCInputButtonMenu)
            now.back = down(GCInputButtonOptions)
        }
        func key(_ which: Set<UInt16>) -> Bool { !keys.isDisjoint(with: which) }
        if key(Key.left) != key(Key.right) { now.x = key(Key.right) ? 1 : -1 }
        if key(Key.up) != key(Key.down) { now.y = key(Key.down) ? 1 : -1 }
        if key(Key.button) { now.button = true }
        if key(Key.start) { now.start = true }
        if key(Key.back) { now.back = true }
        return now
    }
}

// Pads — the game controller and the keyboard, read the same way. Every face button fires, so
// it doesn't matter which one a pad calls A; the shoulders and triggers on the left slow the
// ship, and those on the right are the raster beam, harder the further they are squeezed.

import AppKit
import GameController

final class Pads: ObservableObject {
    /// The connected controller's name, or nil with none.
    @Published private(set) var name: String?
    let rumble = Rumble()
    var onDisconnect: () -> Void = {}

    private static let faces = [GCInputButtonA, GCInputButtonB, GCInputButtonX, GCInputButtonY]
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
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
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
        static let fire: Set<UInt16> = [49, 6], beam: Set<UInt16> = [7, 8]
        static let start: Set<UInt16> = [36, 35], back: Set<UInt16> = [53]
        static let shifts: Set<UInt16> = [56, 60]
        static let all = [left, right, down, up, fire, beam, start, back].reduce(into: Set<UInt16>()) { $0.formUnion($1) }
    }

    /// Notes one of the game's keys going down or up, and says whether it was one.
    private func key(_ event: NSEvent) -> Bool {
        if event.type == .flagsChanged {
            keys.subtract(Key.shifts)
            if event.modifierFlags.contains(.shift) { keys.insert(56) }
            return false
        }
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

    /// A stick, with the slack in the middle taken out and the rest spread over 0 to 1.
    private static func stick(_ pad: GCControllerDirectionPad?) -> Point {
        guard let pad else { return Point() }
        let p = Point(x: Double(pad.xAxis.value), y: -Double(pad.yAxis.value))
        return p.length < 0.2 ? Point() : p.unit * min(1, (p.length - 0.2) / 0.75)
    }

    /// What's held right now, from the controller and the keyboard together.
    func read() -> Held {
        var now = Held()
        if let pad = controller?.physicalInputProfile {
            func down(_ input: String) -> Bool { pad.buttons[input]?.isPressed ?? false }
            now.move = Pads.stick(pad.dpads[GCInputLeftThumbstick])
            let cross = Pads.stick(pad.dpads[GCInputDirectionPad])
            if cross.length > 0 { now.move = cross.unit }
            now.fire = Pads.faces.contains(where: down)
            now.focus = down(GCInputLeftShoulder) || (pad.buttons[GCInputLeftTrigger]?.value ?? 0) > 0.2
            now.beam = down(GCInputRightShoulder) ? 1 : Double(pad.buttons[GCInputRightTrigger]?.value ?? 0)
            now.start = down(GCInputButtonMenu)
            now.back = down(GCInputButtonOptions)
        }
        func key(_ which: Set<UInt16>) -> Bool { !keys.isDisjoint(with: which) }
        let typed = Point(x: (key(Key.right) ? 1 : 0) - (key(Key.left) ? 1 : 0),
                          y: (key(Key.down) ? 1 : 0) - (key(Key.up) ? 1 : 0))
        if typed.length > 0 { now.move = typed.unit }
        if key(Key.fire) { now.fire = true }
        if key(Key.shifts) { now.focus = true }
        if key(Key.beam) { now.beam = 1 }
        if key(Key.start) { now.start = true }
        if key(Key.back) { now.back = true }
        return now
    }
}

extension Rumble {
    func play(_ event: Event) {
        switch event {
        case .killed(_, let kind) where kind == .cube || kind == .eye: shake(0.6, 0.4, 0.15)
        case .beam: shake(0.9, 0.7, 0.15)
        case .full: shake(0.35, 0.9, 0.08)
        case .disk: shake(0.3, 0.6, 0.06)
        case .broke: shake(0.7, 0.8, 0.12)
        case .warning: shake(0.5, 0.1, 0.8)
        case .lost: shake(1, 0.4, 0.5)
        case .bossDied: shake(1, 0.2, 1.4)
        default: break
        }
    }
}

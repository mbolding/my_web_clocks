// Pads — the game controller and the keyboard, read the same way. The right trigger or shoulder
// fires, and so does any face button; the left ones zoom the sight. Which stick does what is
// for Game.swift to say.

import AppKit
import GameController

final class Pads: ObservableObject {
    /// The connected controller's name, or nil with none.
    @Published private(set) var name: String?
    /// Whether it has a second stick, for driving with one to a tread.
    private(set) var hasSticks = false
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
        hasSticks = controller?.physicalInputProfile.dpads[GCInputRightThumbstick] != nil
        rumble.attach(controller)
        if had != nil { onDisconnect() }
    }

    // MARK: Keyboard

    private enum Key {
        static let left: Set<UInt16> = [123, 0], right: Set<UInt16> = [124, 2]
        static let down: Set<UInt16> = [125, 1], up: Set<UInt16> = [126, 13]
        static let fire: Set<UInt16> = [49, 6], zoom: Set<UInt16> = [7, 8]
        static let start: Set<UInt16> = [36, 35], back: Set<UInt16> = [53]
        static let shifts: Set<UInt16> = [56, 60]
        static let all = [left, right, down, up, fire, zoom, start, back].reduce(into: Set<UInt16>()) { $0.formUnion($1) }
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
        let p = Point(x: Double(pad.xAxis.value), y: Double(pad.yAxis.value))
        return p.length < 0.2 ? Point() : p.unit * min(1, (p.length - 0.2) / 0.75)
    }

    /// What's held right now, from the controller and the keyboard together.
    func read() -> Held {
        var now = Held()
        if let pad = controller?.physicalInputProfile {
            func down(_ input: String) -> Bool { pad.buttons[input]?.isPressed ?? false }
            now.left = Pads.stick(pad.dpads[GCInputLeftThumbstick])
            now.right = Pads.stick(pad.dpads[GCInputRightThumbstick])
            let cross = Pads.stick(pad.dpads[GCInputDirectionPad])
            if cross.length > 0 { now.cross = Point(x: cross.x.rounded(), y: cross.y.rounded()) }
            now.press = Pads.faces.contains(where: down)
            func squeeze(_ input: String) -> Double { Double(pad.buttons[input]?.value ?? 0) }
            now.fire = now.press || down(GCInputRightShoulder) || squeeze(GCInputRightTrigger) > 0.35
            now.zoom = down(GCInputLeftShoulder) ? 1 : max(0, squeeze(GCInputLeftTrigger) - 0.08) / 0.92
            now.start = down(GCInputButtonMenu)
            now.back = down(GCInputButtonOptions)
        }
        func key(_ which: Set<UInt16>) -> Bool { !keys.isDisjoint(with: which) }
        let typed = Point(x: (key(Key.right) ? 1 : 0) - (key(Key.left) ? 1 : 0),
                          y: (key(Key.up) ? 1 : 0) - (key(Key.down) ? 1 : 0))
        if typed.length > 0 { now.cross = typed }
        if key(Key.fire) { now.fire = true }
        if key(Key.shifts) || key(Key.zoom) { now.zoom = 1 }
        if key(Key.start) { now.start = true }
        if key(Key.back) { now.back = true }
        return now
    }
}

extension Rumble {
    func play(_ event: Event) {
        switch event {
        case .fired: shake(1, 0.5, 0.18)
        case .loaded: shake(0.3, 0.9, 0.05)
        case .hurt: shake(1, 0.8, 0.35)
        case .whizz: shake(0.35, 0.7, 0.1)
        case .struck: shake(0.4, 0.6, 0.1)
        case .killed(_, let make, _): shake(make == .landship ? 1 : 0.6, 0.2, make == .landship ? 1.4 : 0.35)
        case .felled: shake(0.4, 0.6, 0.08)
        case .crate: shake(0.4, 0.8, 0.1)
        case .lost: shake(1, 0.3, 0.9)
        default: break
        }
    }
}

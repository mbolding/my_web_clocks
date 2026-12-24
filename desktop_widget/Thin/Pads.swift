// Pads — the game controller and the keyboard, read the same way. The right trigger fires the guns
// and the left one a missile. What the sticks do is for Game.swift to say.

import AppKit
import GameController

final class Pads: ObservableObject {
    /// The connected controller's name, or nil with none.
    @Published private(set) var name: String?
    /// Whether it has a second stick, for the speed and the dodge.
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
        // The arrows or WASD.
        static let left: Set<UInt16> = [123, 0], right: Set<UInt16> = [124, 2], down: Set<UInt16> = [125, 1], up: Set<UInt16> = [126, 13]
        static let fire: Set<UInt16> = [49], missile: Set<UInt16> = [7], brake: Set<UInt16> = [6], next: Set<UInt16> = [48]
        static let dodgeLeft: Set<UInt16> = [12], dodgeRight: Set<UInt16> = [14]
        static let start: Set<UInt16> = [36, 35], back: Set<UInt16> = [53]
        static let shifts: Set<UInt16> = [56, 60]
        static let all = [left, right, down, up, fire, missile, brake, next, dodgeLeft, dodgeRight, start, back]
            .reduce(into: Set<UInt16>()) { $0.formUnion($1) }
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
            now.fire = squeeze(GCInputRightTrigger) > 0.3
            now.missile = squeeze(GCInputLeftTrigger) > 0.4
            now.boost = down(GCInputButtonA) || down(GCInputRightShoulder)
            now.brake = down(GCInputButtonB) || down(GCInputLeftShoulder)
            now.next = down(GCInputButtonX) || down(GCInputButtonY)
            now.start = down(GCInputButtonMenu)
            now.back = down(GCInputButtonOptions)
        }
        func key(_ which: Set<UInt16>) -> Bool { !keys.isDisjoint(with: which) }
        let way = Point(x: (key(Key.right) ? 1 : 0) - (key(Key.left) ? 1 : 0), y: (key(Key.up) ? 1 : 0) - (key(Key.down) ? 1 : 0))
        if way.length > 0 { now.cross = way }
        if key(Key.dodgeLeft) != key(Key.dodgeRight) { now.right = Point(x: key(Key.dodgeRight) ? 1 : -1) }
        if key(Key.fire) { now.fire = true }
        if key(Key.missile) { now.missile = true }
        if key(Key.shifts) { now.boost = true }
        if key(Key.brake) { now.brake = true }
        if key(Key.next) { now.next = true }
        if key(Key.start) { now.start = true }
        if key(Key.back) { now.back = true }
        return now
    }
}

extension Rumble {
    func play(_ event: Event) {
        switch event {
        case .shot: shake(0.25, 0.8, 0.03)
        case .launched: shake(0.7, 0.4, 0.3)
        case .struck: shake(0.2, 1, 0.03)
        case .killed(_, let kind, _): shake(kind == .gust || kind == .turret ? 0.6 : 1, 0.2, kind == .engine || kind == .mistral ? 1.0 : 0.35)
        case .hurt(let shield, let much): shake(Float(min(1, (shield ? 0.35 : 0.6) + much / 25)), shield ? 0.4 : 0.8, much > 12 ? 0.3 : 0.10)
        case .shieldGone: shake(1, 0.9, 0.25)
        case .crash: shake(1, 0.4, 0.4)
        case .dodged: shake(0.45, 0.2, 0.15)
        case .boost: shake(0.6, 0.1, 0.3)
        case .locked: shake(0.3, 1, 0.06)
        case .jammed: shake(0.6, 0.6, 0.15)
        case .breaking: shake(1, 0.1, 2.0)
        case .lost: shake(1, 0.3, 0.9)
        default: break
        }
    }
}

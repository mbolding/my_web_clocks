// Pads — the game controller and the keyboard, read the same way. Each trigger fires a gun, the
// right shoulder and the face buttons do the machine's trick, and the left shoulder zooms. What
// the sticks do is for Game.swift to say.

import AppKit
import GameController

final class Pads: ObservableObject {
    /// The connected controller's name, or nil with none.
    @Published private(set) var name: String?
    /// Whether it has a second stick, to aim with.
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
        static let left: Set<UInt16> = [0], right: Set<UInt16> = [2], down: Set<UInt16> = [1], up: Set<UInt16> = [13]
        static let aimLeft: Set<UInt16> = [123], aimRight: Set<UInt16> = [124], aimDown: Set<UInt16> = [125], aimUp: Set<UInt16> = [126]
        static let one: Set<UInt16> = [49], two: Set<UInt16> = [7], trick: Set<UInt16> = [8], square: Set<UInt16> = [3], zoom: Set<UInt16> = [6]
        static let start: Set<UInt16> = [36, 35], back: Set<UInt16> = [53]
        static let shifts: Set<UInt16> = [56, 60]
        static let all = [left, right, down, up, aimLeft, aimRight, aimDown, aimUp, one, two, trick, square, zoom, start, back]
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
            now.one = squeeze(GCInputRightTrigger) > 0.35
            now.two = squeeze(GCInputLeftTrigger) > 0.35
            now.trick = now.press || down(GCInputRightShoulder)
            now.zoom = down(GCInputLeftShoulder) ? 1 : 0
            now.square = down(GCInputLeftThumbstickButton) || down(GCInputRightThumbstickButton)
            now.start = down(GCInputButtonMenu)
            now.back = down(GCInputButtonOptions)
        }
        func key(_ which: Set<UInt16>) -> Bool { !keys.isDisjoint(with: which) }
        func way(_ left: Set<UInt16>, _ right: Set<UInt16>, _ down: Set<UInt16>, _ up: Set<UInt16>) -> Point {
            Point(x: (key(right) ? 1 : 0) - (key(left) ? 1 : 0), y: (key(up) ? 1 : 0) - (key(down) ? 1 : 0))
        }
        let legs = way(Key.left, Key.right, Key.down, Key.up), aim = way(Key.aimLeft, Key.aimRight, Key.aimDown, Key.aimUp)
        if legs.length > 0 { now.cross = legs }
        if aim.length > 0 { now.right = aim * 0.8 }
        if key(Key.one) { now.one = true }
        if key(Key.two) || key(Key.shifts) { now.two = true }
        if key(Key.trick) { now.trick = true }
        if key(Key.square) { now.square = true }
        if key(Key.zoom) { now.zoom = 1 }
        if key(Key.start) { now.start = true }
        if key(Key.back) { now.back = true }
        return now
    }
}

extension Rumble {
    func play(_ event: Event) {
        switch event {
        case .step(let pace): shake(Float(0.25 + 0.35 * pace), 0.25, 0.07)
        case .landed(let hard): shake(Float(0.5 + 0.5 * hard), 0.3, 0.25)
        case .jet: shake(0.5, 0.2, 0.4)
        case .fired(let arm, _):
            switch arm {
            case .repeater: shake(0.35, 0.9, 0.04)
            case .lance: shake(0.55, 1, 0.12)
            case .rockets: shake(0.7, 0.4, 0.3)
            case .scatter: shake(0.8, 0.8, 0.12)
            case .mortar: shake(1, 0.2, 0.25)
            case .hammer, .cannon: shake(1, 0.5, 0.18)
            }
        case .hurt(_, let much): shake(Float(min(1, 0.3 + much / 15)), 0.8, much > 8 ? 0.3 : 0.08)
        case .stripped: shake(1, 1, 0.25)
        case .whizz: shake(0.35, 0.7, 0.1)
        case .killed(_, let kind, _):
            let big = kind.scale > 1 || kind == .giant
            shake(big ? 1 : 0.6, 0.2, big ? 1.4 : 0.35)
        case .torn: shake(0.9, 0.4, 0.4)
        case .fallen: shake(1, 0.2, 1.4)
        case .collapsed: shake(0.5, 0.2, 0.4)
        case .squashed: shake(0.9, 0.7, 0.2)
        case .shutDown: shake(0.8, 0.1, 0.7)
        case .restarted: shake(0.4, 0.5, 0.15)
        case .crate: shake(0.4, 0.8, 0.1)
        case .lost: shake(1, 0.3, 0.9)
        case .blocked: shake(0.35, 1, 0.05)
        case .shield, .mended: shake(0.4, 0.6, 0.2)
        case .charge, .boost: shake(0.8, 0.3, 0.5)
        default: break
        }
    }
}

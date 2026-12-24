// Pads — the game controller and the keyboard, read the same way.
//
// Made with an Xbox controller in mind: the left stick walks at any speed, the right stick
// aims, and how far the left trigger is squeezed is how high the lantern goes. A pad with
// only a D-pad and shoulder buttons plays too, with the shoulders standing in for triggers.
// An Xbox pad says plainly which button is which. Others don't always (a Nintendo-style pad
// may have A and B the other way round, and an 8BitDo Zero 2 poses as a PlayStation one), so
// there the face button that starts the game, which the screen asks for as A, becomes A.

import AppKit
import GameController

/// What's held at this moment.
struct Held: Equatable {
    var walk = Point(), aim = Point()
    var raise = 0.0
    var strike = false, dodge = false, fire = false, eat = false, map = false
    var start = false, back = false
    /// Any of the four face buttons.
    var face: Bool { strike || dodge || eat || map }
}

final class Pads: ObservableObject {
    /// The connected controller's name, or nil with none.
    @Published private(set) var name: String?
    /// What's held at the moment, for the picture of the pad on the title screen.
    @Published private(set) var held = Held()
    private(set) var isXbox = false
    let rumble = Rumble()
    var onDisconnect: () -> Void = {}

    private static let faces = [GCInputButtonA, GCInputButtonB, GCInputButtonX, GCInputButtonY]
    private var controller: GCController?
    private var keys = Set<UInt16>()
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    private var facesDown: [Int] = []
    /// Which of the four faces this pad's A is.
    private var first = 0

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
        // A controller that has just gone can still be listed while its notice is delivered.
        let all = GCController.controllers()
        let had = controller
        controller = all.first { $0 === GCController.current } ?? all.first
        guard controller !== had || name == nil else { return }
        // macOS would otherwise keep these for itself, for screenshots and the like.
        for input in [GCInputButtonMenu, GCInputButtonOptions] {
            controller?.physicalInputProfile.buttons[input]?.preferredSystemGestureState = .disabled
        }
        isXbox = controller?.extendedGamepad is GCXboxGamepad
        name = controller.map { $0.vendorName ?? $0.productCategory }
        first = isXbox ? 0 : UserDefaults.standard.integer(forKey: learned)
        rumble.attach(controller)
        if had != nil && controller !== had { onDisconnect() }
    }

    /// Where the A of a pad by this name is kept.
    private var learned: String { "firstButton \(name ?? "")" }

    // MARK: Keyboard

    private enum Key {
        static let left: Set<UInt16> = [123, 0], right: Set<UInt16> = [124, 2]
        static let down: Set<UInt16> = [125, 1], up: Set<UInt16> = [126, 13]
        static let strike: Set<UInt16> = [6, 49], dodge: Set<UInt16> = [7], fire: Set<UInt16> = [8]
        static let eat: Set<UInt16> = [14], map: Set<UInt16> = [48]
        static let start: Set<UInt16> = [36], back: Set<UInt16> = [53]
        static let shifts: Set<UInt16> = [56, 60]
        static let all = [left, right, down, up, strike, dodge, fire, eat, map, start, back]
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
        let p = Point(x: Double(pad.xAxis.value), y: -Double(pad.yAxis.value))
        return p.length < 0.2 ? Point() : p.unit * min(1, (p.length - 0.2) / 0.75)
    }

    /// What's held right now, from the controller and the keyboard together.
    func read() -> Held {
        var now = Held()
        facesDown = []
        if let pad = controller?.physicalInputProfile {
            func down(_ input: String) -> Bool { pad.buttons[input]?.isPressed ?? false }
            now.walk = Pads.stick(pad.dpads[GCInputLeftThumbstick])
            now.aim = Pads.stick(pad.dpads[GCInputRightThumbstick])
            let cross = Pads.stick(pad.dpads[GCInputDirectionPad])
            if cross.length > 0 { now.walk = cross.unit }

            facesDown = Pads.faces.indices.filter { down(Pads.faces[$0]) }
            // Numbered A B X Y, this swaps the pairs needed to bring `first` to A's place.
            let roles = Set(facesDown.map { $0 ^ first })
            (now.strike, now.dodge, now.eat, now.map) =
                (roles.contains(0), roles.contains(1), roles.contains(2), roles.contains(3))
            let squeeze = Double(pad.buttons[GCInputLeftTrigger]?.value ?? 0)
            now.raise = down(GCInputLeftShoulder) ? 1 : squeeze < 0.08 ? 0 : squeeze
            now.fire = down(GCInputRightTrigger) || down(GCInputRightShoulder)
            now.start = down(GCInputButtonMenu)
            now.back = down(GCInputButtonOptions)
        }
        func key(_ which: Set<UInt16>) -> Bool { !keys.isDisjoint(with: which) }
        let typed = Point(x: (key(Key.right) ? 1 : 0) - (key(Key.left) ? 1 : 0),
                          y: (key(Key.down) ? 1 : 0) - (key(Key.up) ? 1 : 0))
        if typed.length > 0 { now.walk = typed.unit }
        if key(Key.shifts) { now.raise = 1 }
        if key(Key.strike) { now.strike = true }
        if key(Key.dodge) { now.dodge = true }
        if key(Key.fire) { now.fire = true }
        if key(Key.eat) { now.eat = true }
        if key(Key.map) { now.map = true }
        if key(Key.start) { now.start = true }
        if key(Key.back) { now.back = true }
        if now != held { held = now }
        return now
    }

    /// Makes the face button being pressed now A, on a pad that can't be trusted to say.
    func learnFirst() {
        guard !isXbox, name != nil, let face = facesDown.first else { return }
        first = face
        UserDefaults.standard.set(face, forKey: learned)
    }
}

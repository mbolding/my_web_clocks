// Pads — the game controller and the keyboard, read the same way: which way is held, and
// which of the two buttons and Start and Select went down since last time.
//
// Made with an 8BitDo Zero 2 in mind, which in macOS mode (A + Start) poses as a PlayStation
// controller, so it goes by whatever GameController makes of it: the D-pad may arrive as the
// D-pad or as a left stick, and A may arrive as any of the four face buttons. So both
// directions count, and the face button that starts the game becomes Dash, the rest Drop.

import AppKit
import GameController

struct Buttons: Equatable {
    var steer = Point()
    var dash = false, drop = false, start = false, select = false
}

final class Pads: ObservableObject {
    /// The connected controller's name, or nil with none.
    @Published private(set) var name: String?
    /// What's held at the moment, for the picture of the pad on the title screen.
    @Published private(set) var held = Buttons()
    var onDisconnect: () -> Void = {}

    private static let faces = [GCInputButtonA, GCInputButtonB, GCInputButtonX, GCInputButtonY]
    private var controller: GCController?
    private var keys = Set<UInt16>()
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []
    /// Faces that were down last time, to tell which one started the game.
    private var facesDown: [String] = []
    private var dashFace = UserDefaults.standard.string(forKey: "dashButton") ?? GCInputButtonA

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
        let all = GCController.controllers()
        let had = controller
        controller = all.first { $0 === GCController.current } ?? all.first
        // macOS would otherwise keep these for itself, for screenshots and the like.
        for input in [GCInputButtonMenu, GCInputButtonOptions] {
            controller?.physicalInputProfile.buttons[input]?.preferredSystemGestureState = .disabled
        }
        name = controller.map { $0.vendorName ?? $0.productCategory }
        if had != nil && controller == nil { onDisconnect() }
    }

    // MARK: Keyboard

    private enum Key {
        static let left: UInt16 = 123, right: UInt16 = 124, down: UInt16 = 125, up: UInt16 = 126
        static let z: UInt16 = 6, x: UInt16 = 7, space: UInt16 = 49, enter: UInt16 = 36, escape: UInt16 = 53
        static let ours: Set<UInt16> = [left, right, down, up, z, x, space, enter, escape]
    }

    /// Notes one of the game's keys going down or up, and says whether it was one.
    private func key(_ event: NSEvent) -> Bool {
        guard Key.ours.contains(event.keyCode) else { return false }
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
    func read() -> Buttons {
        var now = Buttons()
        facesDown = []
        if let pad = controller?.physicalInputProfile {
            for input in [GCInputDirectionPad, GCInputLeftThumbstick] {
                guard let way = pad.dpads[input] else { continue }
                if way.xAxis.value < -0.5 { now.steer.x = -1 }
                if way.xAxis.value > 0.5 { now.steer.x = 1 }
                if way.yAxis.value > 0.5 { now.steer.y = -1 }
                if way.yAxis.value < -0.5 { now.steer.y = 1 }
            }
            facesDown = Pads.faces.filter { pad.buttons[$0]?.isPressed ?? false }
            now.dash = facesDown.contains(dashFace)
            now.drop = facesDown.contains { $0 != dashFace }
            now.start = pad.buttons[GCInputButtonMenu]?.isPressed ?? false
            now.select = pad.buttons[GCInputButtonOptions]?.isPressed ?? false
        }
        if keys.contains(Key.left) { now.steer.x = -1 }
        if keys.contains(Key.right) { now.steer.x = 1 }
        if keys.contains(Key.up) { now.steer.y = -1 }
        if keys.contains(Key.down) { now.steer.y = 1 }
        if keys.contains(Key.z) || keys.contains(Key.space) { now.dash = true }
        if keys.contains(Key.x) { now.drop = true }
        if keys.contains(Key.enter) { now.start = true }
        if keys.contains(Key.escape) { now.select = true }
        if now != held { held = now }
        return now
    }

    /// Makes the face button being pressed now the one for Dash. Called when a game starts,
    /// which the screen asks for with A.
    func learnDash() {
        guard let face = facesDown.first else { return }
        dashFace = face
        UserDefaults.standard.set(face, forKey: "dashButton")
    }
}

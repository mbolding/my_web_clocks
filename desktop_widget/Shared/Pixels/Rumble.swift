// Rumble — shakes the controller, on pads whose motors macOS can drive, such as an 8BitDo
// Pro 2 or an Xbox pad. What shakes it, and how hard, is up to each game.

import CoreHaptics
import GameController
import os

final class Rumble {
    var off = false {
        // A nudge when it is switched on, so you know whether the pad can feel it at all.
        didSet {
            if off { hush() }
            if oldValue && !off { hello() }
        }
    }
    private var body: CHHapticEngine?
    private var trigger: CHHapticEngine?
    /// Players still going: one let go of too soon can be cut off before it starts.
    private var playing: [(player: CHHapticPatternPlayer, ends: Date)] = []
    /// The hum, one player that goes round and round and is only turned up and down, since a new
    /// one several times a second fills the system's log.
    private var humming: CHHapticAdvancedPatternPlayer?
    private var loud = 0.0
    /// When to try again after it wouldn't start.
    private var waiting = Date.distantPast
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "game", category: "rumble")
    var works: Bool { body != nil }

    func attach(_ controller: GCController?) {
        hush()
        body?.stop()
        trigger?.stop()
        (body, trigger, playing) = (nil, nil, [])
        guard let controller else { return }
        guard let haptics = controller.haptics else {
            log.notice("\(controller.vendorName ?? "pad", privacy: .public) has no haptics")
            return
        }
        // The handles, not .default: on some pads .default picks a motor that barely moves.
        let grips: GCHapticsLocality = haptics.supportedLocalities.contains(.handles) ? .handles : .default
        body = engine(haptics, grips)
        if haptics.supportedLocalities.contains(.rightTrigger) { trigger = engine(haptics, .rightTrigger) }
        log.notice("rumble on \(controller.vendorName ?? "pad", privacy: .public): \(self.body != nil ? "ready" : "no engine", privacy: .public)")
        hello()
    }

    /// The short buzz a console gives when a pad joins.
    private func hello() { shake(0.7, 0.3, 0.25) }

    private func engine(_ haptics: GCDeviceHaptics, _ place: GCHapticsLocality) -> CHHapticEngine? {
        guard let engine = haptics.createEngine(withLocality: place) else { return nil }
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = false
        // Either way its players are gone, so the hum has to be made again.
        engine.resetHandler = { [weak engine, weak self] in
            try? engine?.start()
            DispatchQueue.main.async { self?.hush() }
        }
        engine.stoppedHandler = { [log, weak self] reason in
            log.notice("engine stopped: \(reason.rawValue)")
            DispatchQueue.main.async { self?.hush() }
        }
        do { try engine.start() } catch {
            log.error("engine would not start: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        return engine
    }

    func stop() {
        hush()
        body?.stop()
        trigger?.stop()
    }

    /// Keeps up a hum at this strength until told otherwise, in the right trigger if there is a
    /// motor there; nought stops it. It can be called every frame.
    func hum(_ strength: Double) {
        guard strength > 0, !off, let engine = trigger ?? body else { return hush() }
        if humming == nil {
            guard waiting < Date() else { return }
            let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
            ], relativeTime: 0, duration: 20)
            do {
                try engine.start()
                let player = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [event], parameters: []))
                player.loopEnabled = true
                try player.start(atTime: CHHapticTimeImmediate)
                humming = player
                set(strength)
            } catch {
                log.error("could not hum: \(error.localizedDescription, privacy: .public)")
                waiting = Date() + 5
            }
        } else if abs(strength - loud) > 0.02 { set(strength) }
    }

    private func set(_ strength: Double) {
        loud = strength
        try? humming?.sendParameters([CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: Float(strength), relativeTime: 0)],
                                     atTime: CHHapticTimeImmediate)
    }

    private func hush() {
        try? humming?.stop(atTime: CHHapticTimeImmediate)
        humming = nil
    }

    func shake(_ strength: Float, _ sharpness: Float, _ length: Double, at place: CHHapticEngine? = nil) {
        guard !off, let engine = place ?? body else { return }
        let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: strength),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
        ], relativeTime: 0, duration: length)
        // Starting one that is already going does nothing, and one that went idle needs it.
        try? engine.start()
        let now = Date()
        playing.removeAll { $0.ends < now }
        do {
            let player = try engine.makePlayer(with: CHHapticPattern(events: [event], parameters: []))
            try player.start(atTime: CHHapticTimeImmediate)
            playing.append((player, now + length + 0.5))
        } catch {
            log.error("could not play: \(error.localizedDescription, privacy: .public)")
        }
    }
}

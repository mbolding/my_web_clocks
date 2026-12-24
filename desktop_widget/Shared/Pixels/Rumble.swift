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
    /// The hum, a player that lasts some seconds and is replaced when it's nearly done or the
    /// strength has changed, since a new one several times a second fills the system's log. It
    /// has to be a plain one: macOS 26 drops a pad's haptics altogether when asked for the
    /// advanced kind, the kind that loops.
    private var humming: (player: CHHapticPatternPlayer, strength: Double, since: Date)?
    /// The pad, and when to make its engines again after they've failed: later each time, unless
    /// they had been going well.
    private var pad: GCController?
    private var broke = Date.distantPast, wait = 0.0
    private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "game", category: "rumble")
    var works: Bool { body != nil }

    func attach(_ controller: GCController?) {
        drop()
        (pad, wait) = (nil, 0)
        guard let controller else { return }
        guard let haptics = controller.haptics else {
            log.notice("\(controller.vendorName ?? "pad", privacy: .public) has no haptics")
            return
        }
        pad = controller
        build(haptics)
        log.notice("rumble on \(controller.vendorName ?? "pad", privacy: .public): \(self.body != nil ? "ready" : "no engine", privacy: .public)")
        hello()
    }

    private func drop() {
        hush()
        body?.stop()
        trigger?.stop()
        (body, trigger, playing) = (nil, nil, [])
    }

    private func build(_ haptics: GCDeviceHaptics) {
        // The handles, not .default: on some pads .default picks a motor that barely moves.
        let grips: GCHapticsLocality = haptics.supportedLocalities.contains(.handles) ? .handles : .default
        body = engine(haptics, grips)
        if haptics.supportedLocalities.contains(.rightTrigger) { trigger = engine(haptics, .rightTrigger) }
    }

    /// Lets go of engines that have stopped working, which they don't get over by themselves.
    private func fail(_ what: String, _ error: Error) {
        let now = Date()
        wait = now.timeIntervalSince(broke) > 90 ? 2 : min(60, max(2, wait * 2))
        broke = now
        log.error("could not \(what, privacy: .public): \(error.localizedDescription, privacy: .public); trying again in \(self.wait) s")
        drop()
    }

    /// Whether there's an engine, once any that failed has been made again.
    private func ready() -> Bool {
        if body == nil, let haptics = pad?.haptics, Date().timeIntervalSince(broke) > wait {
            build(haptics)
            if body == nil { (broke, wait) = (Date(), min(60, max(2, wait * 2))) }
        }
        return body != nil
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
        guard strength > 0, !off, ready(), let engine = trigger ?? body else { return hush() }
        let now = Date(), long = 6.0
        if let humming {
            let age = now.timeIntervalSince(humming.since)
            guard age > long - 0.3 || (age > 0.25 && abs(strength - humming.strength) > 0.025) else { return }
        }
        do {
            let player = try play(engine, Float(strength), 0.2, long)
            hush()
            humming = (player, strength, now)
        } catch { fail("hum", error) }
    }

    private func hush() {
        try? humming?.player.stop(atTime: CHHapticTimeImmediate)
        humming = nil
    }

    func shake(_ strength: Float, _ sharpness: Float, _ length: Double) {
        guard !off, ready(), let engine = body else { return }
        let now = Date()
        playing.removeAll { $0.ends < now }
        do { playing.append((try play(engine, strength, sharpness, length), now + length + 0.5)) } catch { fail("play", error) }
    }

    private func play(_ engine: CHHapticEngine, _ strength: Float, _ sharpness: Float, _ length: Double) throws -> CHHapticPatternPlayer {
        let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: strength),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
        ], relativeTime: 0, duration: length)
        // Starting one that is already going does nothing, and one that went idle needs it.
        try engine.start()
        let player = try engine.makePlayer(with: CHHapticPattern(events: [event], parameters: []))
        try player.start(atTime: CHHapticTimeImmediate)
        return player
    }
}

// Rumble — shakes the controller, on pads whose motors macOS can drive, such as an 8BitDo
// Pro 2 or an Xbox pad. The raster beam hums in the right trigger if there is a motor there.

import CoreHaptics
import GameController
import os

final class Rumble {
    var off = false {
        // A nudge when it is switched on, so you know whether the pad can feel it at all.
        didSet { if oldValue && !off { hello() } }
    }
    private var body: CHHapticEngine?
    private var trigger: CHHapticEngine?
    /// Players still going: one let go of too soon can be cut off before it starts.
    private var playing: [(player: CHHapticPatternPlayer, ends: Date)] = []
    private var hummed = Date.distantPast
    private let log = Logger(subsystem: "com.mbolding.copperhead", category: "rumble")
    var works: Bool { body != nil }

    func attach(_ controller: GCController?) {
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
        engine.resetHandler = { [weak engine] in try? engine?.start() }
        engine.stoppedHandler = { [log] reason in log.notice("engine stopped: \(reason.rawValue)") }
        do { try engine.start() } catch {
            log.error("engine would not start: \(error.localizedDescription, privacy: .public)")
            return nil
        }
        return engine
    }

    func stop() {
        body?.stop()
        trigger?.stop()
    }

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

    /// Keeps up a hum for as long as the raster beam is on, stronger the taller it is.
    func hum(_ beam: Double) {
        guard beam > 0 else { return hummed = .distantPast }
        let now = Date()
        guard now.timeIntervalSince(hummed) > 0.1 else { return }
        hummed = now
        shake(Float(0.2 + beam / 40), 0.2, 0.12, at: trigger ?? body)
    }

    private func shake(_ strength: Float, _ sharpness: Float, _ length: Double, at place: CHHapticEngine? = nil) {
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

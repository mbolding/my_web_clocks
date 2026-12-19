// Rumble — shakes the controller, on pads whose motors macOS can drive. An Xbox pad has two
// in the grips and one in each trigger; throwing fire kicks the right trigger if it can.

import CoreHaptics
import GameController

final class Rumble {
    var off = false
    private var body: CHHapticEngine?
    private var trigger: CHHapticEngine?
    var works: Bool { body != nil }

    func attach(_ controller: GCController?) {
        body?.stop()
        trigger?.stop()
        (body, trigger) = (nil, nil)
        guard let haptics = controller?.haptics else { return }
        body = engine(haptics, .default)
        if haptics.supportedLocalities.contains(.rightTrigger) { trigger = engine(haptics, .rightTrigger) }
    }

    private func engine(_ haptics: GCDeviceHaptics, _ place: GCHapticsLocality) -> CHHapticEngine? {
        guard let engine = haptics.createEngine(withLocality: place) else { return nil }
        engine.playsHapticsOnly = true
        engine.resetHandler = { [weak engine] in try? engine?.start() }
        do { try engine.start() } catch { return nil }
        return engine
    }

    func stop() {
        body?.stop()
        trigger?.stop()
    }

    func play(_ event: Event) {
        switch event {
        case .struck: shake(0.45, 0.6, 0.07)
        case .killed(_, let kind): kind == .snuffer ? shake(1, 0.3, 1.1) : shake(0.65, 0.5, 0.12)
        case .smashed: shake(0.35, 0.9, 0.06)
        case .threw: shake(0.8, 0.8, 0.09, at: trigger ?? body)
        case .hurt: shake(1, 0.4, 0.3)
        case .lit: shake(0.4, 0.1, 0.45)
        case .opened: shake(0.5, 0.2, 0.3)
        case .roared: shake(0.6, 0.1, 0.4)
        case .died: shake(1, 0.2, 0.8)
        case .won: shake(0.6, 0.2, 1)
        default: break
        }
    }

    private func shake(_ strength: Float, _ sharpness: Float, _ length: Double, at place: CHHapticEngine? = nil) {
        guard !off, let engine = place ?? body else { return }
        let event = CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: strength),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
        ], relativeTime: 0, duration: length)
        // Starting one that is already going does nothing, and one that went idle needs it.
        try? engine.start()
        if let pattern = try? CHHapticPattern(events: [event], parameters: []) {
            try? engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        }
    }
}

// Sounds — a meow, a purr, the train and the plane, worked out here as notes and noise
// rather than played from files.

import AVFoundation

final class Sounds {
    enum Event { case meow, purr, chuff, whoosh, arrive, nom, clink, page, tap }

    var muted = false
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private var rate: Double { format.sampleRate }

    init() {
        for _ in 0..<4 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        engine.mainMixerNode.outputVolume = 0.3
    }

    func play(_ event: Event) {
        guard !muted else { return }
        switch event {
        case .meow: render(0.55) { t, _ in
            // A rising then falling "mee-ow", with a little nasal buzz.
            let f = 520 + 380 * sin(.pi * min(1, t / 0.55)) - 120 * t
            return (f, 0.5 * sin(.pi * min(1, t / 0.55)), 0.35)
        }
        case .purr: render(1.4) { t, _ in
            let throb = 0.5 + 0.5 * sin(2 * .pi * 24 * t)
            return (55, 0.6 * throb * sin(.pi * t / 1.4), 0.9)
        }
        case .chuff: noise(1.2) { t in
            let beat = pow(max(0, sin(2 * .pi * 3.2 * t)), 6)
            return beat * (1 - t / 1.2) * 0.5
        }
        case .whoosh: noise(1.6) { t in sin(.pi * t / 1.6) * 0.35 }
        case .arrive: notes([(784, 0.12), (988, 0.12), (1175, 0.12), (1568, 0.35)])
        case .nom: notes([(330, 0.06), (0, 0.05), (360, 0.06), (0, 0.05), (330, 0.07)])
        case .clink: notes([(2093, 0.05), (2637, 0.3)])
        case .page: noise(0.18) { t in (1 - t / 0.18) * 0.25 }
        case .tap: notes([(880, 0.04)])
        }
    }

    /// Plays a tone whose pitch, loudness and buzz follow `shape` over `length` seconds.
    private func render(_ length: Double, _ shape: (Double, Int) -> (Double, Double, Double)) {
        let count = Int(length * rate)
        var phase = 0.0
        schedule(count) { i in
            let t = Double(i) / self.rate
            let (f, amp, buzz) = shape(t, i)
            phase += f / self.rate
            let tone = sin(2 * .pi * phase) + buzz * sin(4 * .pi * phase) + buzz * 0.5 * sin(6 * .pi * phase)
            return tone * amp * min(1, Double(i) / 200) * 0.5
        }
    }

    private func notes(_ list: [(Double, Double)]) {
        var marks: [(start: Int, count: Int, f: Double)] = []
        var at = 0
        for (f, len) in list {
            let n = Int(len * rate)
            marks.append((at, n, f))
            at += n
        }
        var phase = 0.0
        schedule(at) { i in
            guard let m = marks.last(where: { $0.start <= i }), m.f > 0 else { return 0 }
            let t = Double(i - m.start) / Double(m.count)
            phase += m.f / self.rate
            return (sin(2 * .pi * phase) + 0.2 * sin(4 * .pi * phase)) * min(1, Double(i - m.start) / 100) * pow(1 - t, 1.2) * 0.45
        }
    }

    private func noise(_ length: Double, _ envelope: @escaping (Double) -> Double) {
        var low = 0.0
        schedule(Int(length * rate)) { i in
            low += (Double.random(in: -1...1) - low) * 0.12
            return low * envelope(Double(i) / self.rate) * 2
        }
    }

    private func schedule(_ count: Int, _ sample: (Int) -> Double) {
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        guard count > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let samples = buffer.floatChannelData?[0] else { return }
        for i in 0..<count { samples[i] = Float(max(-1, min(1, sample(i)))) }
        buffer.frameLength = AVAudioFrameCount(count)
        let player = players[next]
        next = (next + 1) % players.count
        player.stop()
        player.scheduleBuffer(buffer)
        player.play()
    }
}

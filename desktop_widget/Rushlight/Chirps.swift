// Chirps — the sounds, each a few short notes or puffs of noise worked out here rather than
// played from files.

import AVFoundation

final class Chirps {
    var muted = false
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!

    /// A note sliding from one pitch to another, in hertz, over some seconds, with some part
    /// of it noise.
    private struct Note {
        var from: Double, to: Double, length: Double, noise: Double
        init(_ from: Double, _ to: Double, _ length: Double, noise: Double = 0) {
            (self.from, self.to, self.length, self.noise) = (from, to, length, noise)
        }
    }

    init() {
        for _ in 0..<6 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        engine.mainMixerNode.outputVolume = 0.3
    }

    func play(_ event: Event) {
        switch event {
        case .swung: sound([Note(500, 240, 0.08, noise: 0.85)], 0.35)
        case .dodged: sound([Note(260, 480, 0.1, noise: 0.6)], 0.35)
        case .threw: sound([Note(700, 180, 0.2, noise: 0.5)], 0.7)
        case .dry: sound([Note(180, 170, 0.06), Note(150, 140, 0.08)], 0.5)
        case .struck: sound([Note(320, 140, 0.08, noise: 0.4)], 0.8)
        case .killed(_, let kind):
            sound(kind == .snuffer ? [Note(300, 60, 0.9, noise: 0.4)] : [Note(420, 90, 0.16, noise: 0.35)], 0.9)
        case .burst(_, let fire): sound([Note(fire ? 200 : 500, 90, 0.1, noise: 0.8)], 0.4)
        case .smashed: sound([Note(900, 300, 0.05, noise: 0.8), Note(600, 200, 0.07, noise: 0.9)], 0.6)
        case .got(.coin, _): sound([Note(988, 988, 0.05), Note(1319, 1319, 0.12)], 0.6)
        case .got(.oil, _): sound([Note(300, 520, 0.07), Note(380, 660, 0.09)], 0.6)
        case .got(.bread, _): sound([Note(523, 523, 0.06), Note(659, 659, 0.08)], 0.6)
        case .ate: sound([Note(392, 392, 0.07), Note(523, 523, 0.07), Note(659, 659, 0.12)], 0.7)
        case .hurt: sound([Note(240, 90, 0.25, noise: 0.3)], 1)
        case .noticed: sound([Note(1100, 1400, 0.06), Note(1400, 1100, 0.06)], 0.35)
        case .lit(_, let left):
            sound([Note(262, 262, 0.09), Note(392, 392, 0.09), Note(523, 523, 0.18)]
                  + (left == 0 ? [Note(659, 659, 0.1), Note(784, 784, 0.3)] : []), 0.8)
        case .opened: sound([523, 659, 784, 1047].map { Note($0, $0, 0.09) }, 0.8)
        case .roared: sound([Note(95, 60, 0.45, noise: 0.25)], 1)
        case .descended: sound([392, 330, 262, 196].map { Note($0, $0, 0.11) }, 0.7)
        case .won: sound([392, 523, 659, 784, 659, 784, 1047].map { Note($0, $0, 0.14) }, 0.9)
        case .died: sound([Note(330, 320, 0.18), Note(262, 250, 0.18), Note(175, 110, 0.55)], 0.9)
        }
    }

    private func sound(_ notes: [Note], _ volume: Double) {
        guard !muted, !notes.isEmpty else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        let rate = format.sampleRate
        let total = notes.reduce(0) { $0 + Int($1.length * rate) }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total)),
              let samples = buffer.floatChannelData?[0] else { return }
        var at = 0, phase = 0.0, hiss = 0.0
        for note in notes {
            let count = Int(note.length * rate)
            for i in 0..<count {
                let t = Double(i) / Double(count)
                let pitch = note.from + (note.to - note.from) * t
                phase += pitch / rate
                // Noise through a simple filter that follows the pitch.
                hiss += (Double.random(in: -1...1) - hiss) * min(1, pitch * 12 / rate)
                let tone = sin(2 * .pi * phase) + 0.3 * sin(6 * .pi * phase)
                let fade = min(1, Double(i) / 100) * pow(1 - t, 0.8)
                samples[at + i] = Float((tone * (1 - note.noise) + hiss * 2 * note.noise) * fade * volume * 0.7)
            }
            at += count
        }
        buffer.frameLength = AVAudioFrameCount(total)
        let player = players[next]
        next = (next + 1) % players.count
        player.stop()
        player.scheduleBuffer(buffer)
        player.play()
    }
}

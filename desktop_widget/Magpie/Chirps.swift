// Chirps — the sounds, each a few short notes worked out here rather than played from files.

import AVFoundation

final class Chirps {
    var muted = false
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!

    /// A note sliding from one pitch to another, in hertz, over some seconds.
    private struct Note {
        var from: Double, to: Double, length: Double
        init(_ from: Double, _ to: Double, _ length: Double) { (self.from, self.to, self.length) = (from, to, length) }
    }

    init() {
        for _ in 0..<4 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }
        engine.mainMixerNode.outputVolume = 0.35
    }

    func play(_ event: Event) {
        switch event {
        case .picked: sound([Note(1300, 1900, 0.05), Note(2100, 2100, 0.07)])
        case .dropped: sound([Note(1500, 700, 0.12)])
        case .banked(let n, _): sound((0..<n).map { Note(660 * pow(2, Double([0, 4, 7, 12, 16, 19][min($0, 5)]) / 12), 0, 0.07) })
        case .dashed: sound([Note(300, 900, 0.1)])
        case .spotted: sound([Note(420, 400, 0.12), Note(0, 0, 0.04), Note(420, 330, 0.2)])
        case .caught: sound([Note(900, 200, 0.18), Note(260, 110, 0.25)])
        case .nightOver: sound([Note(523, 523, 0.1), Note(659, 659, 0.1), Note(784, 784, 0.1), Note(1047, 1047, 0.25)])
        case .gameOver: sound([Note(440, 440, 0.16), Note(349, 349, 0.16), Note(262, 250, 0.4)])
        }
    }

    private func sound(_ notes: [Note]) {
        guard !muted, !notes.isEmpty else { return }
        if !engine.isRunning {
            do { try engine.start() } catch { return }
        }
        let rate = format.sampleRate
        let total = notes.reduce(0) { $0 + Int($1.length * rate) }
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(total)),
              let samples = buffer.floatChannelData?[0] else { return }
        var at = 0, phase = 0.0
        for note in notes {
            let count = Int(note.length * rate)
            // A note to 0 holds its pitch.
            let end = note.to == 0 ? note.from : note.to
            for i in 0..<count {
                let t = Double(i) / Double(count)
                phase += (note.from + (end - note.from) * t) / rate
                let fade = min(1, Double(i) / 120) * pow(1 - t, 0.7)
                samples[at + i] = Float((sin(2 * .pi * phase) + 0.25 * sin(6 * .pi * phase)) * fade * 0.6)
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

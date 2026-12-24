// Sound — plays what Tunes.swift works out: one tune going round, faster as time runs out, and
// the short sounds over it.

import AVFoundation

final class Sound {
    var music = true { didSet { tune.volume = music ? Sound.loudness : 0 } }
    var effects = true

    private static let loudness: Float = 0.5
    private let engine = AVAudioEngine()
    private let tune = AVAudioPlayerNode()
    private let pace = AVAudioUnitVarispeed()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private let stereo = AVAudioFormat(standardFormatWithSampleRate: Tune.rate, channels: 2)!
    private let mono = AVAudioFormat(standardFormatWithSampleRate: Tune.rate, channels: 1)!
    /// Everything is worked out once, off the main thread, the title's tune first.
    private var tunes: [Game.Song: AVAudioPCMBuffer] = [:]
    private var noises: [Cue: AVAudioPCMBuffer] = [:]
    /// The tune that is on.
    private var song = Game.Song.none
    private var paused = false
    private var watching: NSObjectProtocol?

    init() {
        engine.attach(tune)
        engine.attach(pace)
        engine.connect(tune, to: pace, format: stereo)
        engine.connect(pace, to: engine.mainMixerNode, format: stereo)
        for _ in 0..<10 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: mono)
            players.append(player)
        }
        tune.volume = Sound.loudness
        engine.mainMixerNode.outputVolume = 0.8
        // Headphones going in or out stops the engine; forgetting the tune starts it again.
        watching = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine,
                                                          queue: .main) { [weak self] _ in self?.song = .none }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in self?.prepare() }
    }

    deinit { if let watching { NotificationCenter.default.removeObserver(watching) } }

    private func prepare() {
        for cue in Cue.allCases {
            let buffer = fill(mono, [cue.play()])
            DispatchQueue.main.async { self.noises[cue] = buffer }
        }
        let list: [(Game.Song, Tune)] = [(.title, .title)] + Kind.allCases.map { (.game($0), .of($0)) }
        for (song, tune) in list {
            let wave = tune.play(), buffer = fill(stereo, [wave.left, wave.right])
            DispatchQueue.main.async { self.tunes[song] = buffer }
        }
    }

    private func fill(_ format: AVAudioFormat, _ channels: [[Float]]) -> AVAudioPCMBuffer? {
        let count = channels[0].count
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(count)),
              let data = buffer.floatChannelData else { return nil }
        buffer.frameLength = AVAudioFrameCount(count)
        for (i, channel) in channels.enumerated() { data[i].update(from: channel, count: count) }
        return buffer
    }

    private func running() -> Bool {
        if engine.isRunning { return true }
        do { try engine.start() } catch { return false }
        return true
    }

    /// Sees that the right tune is playing. Called every frame.
    func keep(_ wanted: Game.Song, paused pause: Bool, hurry: Bool) {
        pace.rate = hurry ? 1.16 : 1
        if wanted != song {
            tune.stop()
            guard wanted != .none else { return song = .none }
            // Not ready yet: try again next frame.
            guard let buffer = tunes[wanted], running() else { return song = .none }
            tune.scheduleBuffer(buffer, at: nil, options: .loops)
            tune.play()
            (song, paused) = (wanted, false)
        }
        guard song != .none, pause != paused else { return }
        paused = pause
        if pause { tune.pause() } else if running() { tune.play() }
    }

    func play(_ cue: Cue) {
        guard effects, let buffer = noises[cue], running() else { return }
        let player = players[next]
        next = (next + 1) % players.count
        player.stop()
        player.scheduleBuffer(buffer)
        player.play()
    }
}

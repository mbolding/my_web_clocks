// Sound — plays what Tunes.swift works out: one tune going round, the short sounds over it, and
// an engine for each tread, on its own side, that runs faster as the tread does.

import AVFoundation

final class Sound {
    var music = true { didSet { tune.volume = music ? Sound.loudness : 0 } }
    var effects = true

    var engine = true

    private static let loudness: Float = 0.38
    private let desk = AVAudioEngine()
    private let tune = AVAudioPlayerNode()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    /// Each tread's engine: its loop, what speeds it up, and what puts it on its side.
    private let treads = (0..<2).map { _ in (loop: AVAudioPlayerNode(), pace: AVAudioUnitVarispeed(), side: AVAudioMixerNode()) }
    private var throb: AVAudioPCMBuffer?
    private var pace = [0.0, 0.0], running = false
    private let stereo = AVAudioFormat(standardFormatWithSampleRate: Tune.rate, channels: 2)!
    private let mono = AVAudioFormat(standardFormatWithSampleRate: Tune.rate, channels: 1)!
    /// Everything is worked out once, off the main thread, the title's tune first.
    private var tunes: [Game.Song: AVAudioPCMBuffer] = [:]
    private var noises: [Noise: AVAudioPCMBuffer] = [:]
    /// The tune that is on.
    private var song = Game.Song.none
    private var paused = false
    private var watching: NSObjectProtocol?

    init() {
        desk.attach(tune)
        desk.connect(tune, to: desk.mainMixerNode, format: stereo)
        for _ in 0..<10 {
            let player = AVAudioPlayerNode()
            desk.attach(player)
            desk.connect(player, to: desk.mainMixerNode, format: mono)
            players.append(player)
        }
        for (i, tread) in treads.enumerated() {
            desk.attach(tread.loop)
            desk.attach(tread.pace)
            desk.attach(tread.side)
            desk.connect(tread.loop, to: tread.pace, format: mono)
            desk.connect(tread.pace, to: tread.side, format: mono)
            desk.connect(tread.side, to: desk.mainMixerNode, format: stereo)
            tread.side.pan = i == 0 ? -0.7 : 0.7
        }
        tune.volume = Sound.loudness
        desk.mainMixerNode.outputVolume = 0.8
        // Headphones going in or out stops the engine; forgetting the tune starts it again.
        watching = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: desk,
                                                          queue: .main) { [weak self] _ in
            self?.song = .none
            self?.running = false
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in self?.prepare() }
    }

    deinit { if let watching { NotificationCenter.default.removeObserver(watching) } }

    private func prepare() {
        for noise in Noise.allCases {
            let buffer = fill(mono, [noise.play()])
            DispatchQueue.main.async { self.noises[noise] = buffer }
        }
        let throb = fill(mono, [Tune.engine()])
        DispatchQueue.main.async { self.throb = throb }
        let list: [(Game.Song, Tune)] = [(.title, .title)] + Tune.fields.enumerated().map { (.field($0.offset), $0.element) }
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

    private func ready() -> Bool {
        if desk.isRunning { return true }
        do { try desk.start() } catch { return false }
        return true
    }

    /// Sees that the right tune is playing. Called every frame.
    func keep(_ wanted: Game.Song, paused pause: Bool) {
        if wanted != song {
            tune.stop()
            guard wanted != .none else { return song = .none }
            // Not ready yet: try again next frame.
            guard let buffer = tunes[wanted], ready() else { return song = .none }
            tune.scheduleBuffer(buffer, at: nil, options: .loops)
            tune.play()
            (song, paused) = (wanted, false)
        }
        guard song != .none, pause != paused else { return }
        paused = pause
        if pause { tune.pause() } else if ready() { tune.play() }
    }

    /// Runs the engines at the speed of the treads, each 0 to 1, or stops them with nil. Called every frame.
    func run(_ speeds: (left: Double, right: Double)?) {
        guard engine, let speeds, let throb, ready() else {
            if running { for tread in treads { tread.loop.stop() } }
            return running = false
        }
        if !running {
            running = true
            pace = [0, 0]
            for tread in treads {
                tread.loop.scheduleBuffer(throb, at: nil, options: .loops)
                tread.loop.play()
            }
        }
        for (i, speed) in [speeds.left, speeds.right].enumerated() {
            pace[i] += (speed - pace[i]) * 0.15
            // The right one a shade slower, so that the two beat against each other.
            treads[i].pace.rate = Float((0.62 + pace[i] * 0.95) * (i == 0 ? 1 : 0.985))
            treads[i].side.outputVolume = Float(0.10 + pace[i] * 0.16)
        }
    }

    func play(_ noise: Noise) {
        guard effects, let buffer = noises[noise], ready() else { return }
        let player = players[next]
        next = (next + 1) % players.count
        player.stop()
        player.scheduleBuffer(buffer)
        player.play()
    }
}

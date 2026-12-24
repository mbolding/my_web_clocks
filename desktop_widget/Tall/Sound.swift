// Sound — plays what Tunes.swift works out: one tune going round, the short sounds over it, the
// machine's own hum, which rises with the heat or the speed, and the whir of the torso going round.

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
    /// The engine and the whir: a loop each, and what speeds it up.
    private let loops = (0..<2).map { _ in (loop: AVAudioPlayerNode(), pace: AVAudioUnitVarispeed()) }
    private var hums: [Hum: AVAudioPCMBuffer] = [:]
    private var pace = [0.0, 0.0]
    /// Which engine is running, if one is.
    private var running: Hum?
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
        for (loop, pace) in loops {
            desk.attach(loop)
            desk.attach(pace)
            desk.connect(loop, to: pace, format: mono)
            desk.connect(pace, to: desk.mainMixerNode, format: mono)
        }
        tune.volume = Sound.loudness
        desk.mainMixerNode.outputVolume = 0.8
        // Headphones going in or out stops the engine; forgetting the tune starts it again.
        watching = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: desk,
                                                          queue: .main) { [weak self] _ in
            self?.song = .none
            self?.running = nil
        }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in self?.prepare() }
    }

    deinit { if let watching { NotificationCenter.default.removeObserver(watching) } }

    private func prepare() {
        for noise in Noise.allCases {
            let buffer = fill(mono, [noise.play()])
            DispatchQueue.main.async { self.noises[noise] = buffer }
        }
        for hum in Hum.allCases {
            let buffer = fill(mono, [hum.play()])
            DispatchQueue.main.async { self.hums[hum] = buffer }
        }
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

    /// Keeps the machine running, or stops it with nil. Called every frame.
    func run(_ engine: (walks: Bool, work: Double, twist: Double)?) {
        let wanted = engine.map { $0.walks ? Hum.walker : .tank }
        guard self.engine, let engine, let wanted, let hum = hums[wanted], let whir = hums[.whir], ready() else {
            if running != nil { for (loop, _) in loops { loop.stop() } }
            return running = nil
        }
        if running != wanted {
            (running, pace) = (wanted, [0, 0])
            for (i, buffer) in [hum, whir].enumerated() {
                loops[i].loop.stop()
                loops[i].loop.volume = 0
                loops[i].loop.scheduleBuffer(buffer, at: nil, options: .loops)
                loops[i].loop.play()
            }
        }
        pace[0] += (engine.work - pace[0]) * 0.12
        pace[1] += (engine.twist - pace[1]) * 0.25
        loops[0].pace.rate = Float((engine.walks ? 0.75 : 0.62) + pace[0] * (engine.walks ? 0.6 : 0.95))
        loops[0].loop.volume = Float(engine.walks ? 0.10 + pace[0] * 0.10 : 0.14 + pace[0] * 0.2)
        loops[1].pace.rate = Float(0.7 + pace[1] * 0.6)
        loops[1].loop.volume = Float(min(1, pace[1] * 1.6) * 0.09)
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

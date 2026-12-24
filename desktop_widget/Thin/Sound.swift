// Sound — plays what Tunes.swift works out: one tune going round, the short sounds over it, and
// your engines, which rise with the speed.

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
    /// The engines: a loop, and what speeds it up.
    private let loop = AVAudioPlayerNode(), pace = AVAudioUnitVarispeed()
    private var hum: AVAudioPCMBuffer?
    private var work = 0.0, running = false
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
        desk.attach(loop)
        desk.attach(pace)
        desk.connect(loop, to: pace, format: mono)
        desk.connect(pace, to: desk.mainMixerNode, format: mono)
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
        let hum = fill(mono, [Tune.engine()])
        DispatchQueue.main.async { self.hum = hum }
        let list: [(Game.Song, Tune)] = [(.title, .title)] + Tune.missions.enumerated().map { (.mission($0.offset), $0.element) }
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

    /// Keeps the engines running, or stops them with nil. Called every frame.
    func run(_ engine: Double?) {
        guard self.engine, let engine, let hum, ready() else {
            if running { loop.stop() }
            return running = false
        }
        if !running {
            (running, work) = (true, engine)
            loop.scheduleBuffer(hum, at: nil, options: .loops)
            loop.play()
        }
        work += (engine - work) * 0.10
        pace.rate = Float(0.65 + work * 0.85)
        loop.volume = Float(0.10 + work * 0.16)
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

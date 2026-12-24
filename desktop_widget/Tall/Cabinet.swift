// Cabinet — what the game sits in on a Mac: the window, the clock that drives it, and the
// wires from the game to the pad, the sound and the rumble.

import SwiftUI
import AppKit
import QuartzCore

final class Cabinet: ObservableObject {
    let game = Game()
    let pads = Pads()
    private let sound = Sound()

    private static func setting(_ key: String) -> Bool { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
    @Published var music = Cabinet.setting("music") {
        didSet { sound.music = music; UserDefaults.standard.set(music, forKey: "music") }
    }
    @Published var effects = Cabinet.setting("effects") {
        didSet { sound.effects = effects; UserDefaults.standard.set(effects, forKey: "effects") }
    }
    /// The sound of your own machine running.
    @Published var engine = Cabinet.setting("engine") {
        didSet { sound.engine = engine; UserDefaults.standard.set(engine, forKey: "engine") }
    }
    @Published var rumble = Cabinet.setting("rumble") {
        didSet { pads.rumble.off = !rumble; UserDefaults.standard.set(rumble, forKey: "rumble") }
    }
    /// Whether the picture has the lines and glow of a tube.
    @Published var tube = Cabinet.setting("tube") {
        didSet { UserDefaults.standard.set(tube, forKey: "tube") }
    }

    private var awake: NSObjectProtocol?
    private var watching: NSObjectProtocol?

    init() {
        sound.music = music
        sound.effects = effects
        sound.engine = engine
        pads.rumble.off = !rumble
        pads.onDisconnect = { [weak self] in self?.game.pause() }
        watching = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification,
                                                          object: nil, queue: .main) { [weak self] _ in self?.game.pause() }
    }

    deinit { if let watching { NotificationCenter.default.removeObserver(watching) } }

    /// Moves the game on by the time since the last frame.
    func tick(_ dt: Double) {
        game.hasPad = pads.name != nil
        game.hasSticks = pads.hasSticks
        game.update(dt, pads.read())
        var said = Set<Noise>()
        for event in game.events {
            pads.rumble.play(event)
            // One of each kind a frame is plenty.
            if let noise = Noise(event), said.insert(noise).inserted { sound.play(noise) }
        }
        if game.ticked { sound.play(.tick) }
        if game.bought { sound.play(.bought) }
        // The machine running, felt through the floor in a tank; a walker is felt a step at a time.
        let engine = game.engine
        sound.run(engine)
        let going = engine.map { $0.walks ? 0 : $0.work } ?? 0
        pads.rumble.hum(going > 0.3 ? 0.10 + going * 0.10 : 0)
        sound.keep(game.song, paused: game.phase == .paused)
        stayAwake(game.phase == .playing)
    }

    /// A controller doesn't count as using the Mac, so keep the display on while playing.
    private func stayAwake(_ on: Bool) {
        if on, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleDisplaySleepDisabled, .latencyCritical],
                                                          reason: "Playing Tall Order")
        } else if !on, let token = awake {
            ProcessInfo.processInfo.endActivity(token)
            awake = nil
        }
    }
}

struct CabinetView: View {
    @ObservedObject var cabinet: Cabinet

    var body: some View {
        VStack(spacing: 0) {
            Tube(cabinet: cabinet)
                .aspectRatio(Double(Screen.width) / Double(Screen.height), contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityLabel("Tall Order, a battle of walkers and tanks")
            StatusBar(pads: cabinet.pads)
        }
        .background(.black)
        .environment(\.colorScheme, .dark)
        .frame(minWidth: 576, minHeight: 352)
    }
}

/// Whether a controller is connected, along the bottom, with how to connect one if not.
struct StatusBar: View {
    @ObservedObject var pads: Pads

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "gamecontroller.fill")
                .foregroundStyle(pads.name == nil ? Color.white.opacity(0.35) : .orange)
            if let name = pads.name {
                Text("\(name) connected\(pads.rumble.works ? "" : ", no rumble")")
            } else {
                Text("No controller, using the keyboard")
                Button("Bluetooth Settings…") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings")!)
                }
                .buttonStyle(.link)
            }
            Spacer()
        }
        .font(.callout)
        .foregroundStyle(.white.opacity(0.75))
        .padding(.horizontal, 12)
        .frame(height: 28)
    }
}

/// The picture, drawn by the game on its own small screen and put up by Metal.
struct Tube: NSViewRepresentable {
    let cabinet: Cabinet
    func makeNSView(context: Context) -> TubeView { TubeView(cabinet) }
    func updateNSView(_ view: TubeView, context: Context) {}
}

final class TubeView: NSView {
    private let cabinet: Cabinet
    private let screen = Screen(width: Screen.width, height: Screen.height)
    private let glass: Glass?
    private let metal = CAMetalLayer()
    private var link: CADisplayLink?
    private var last: Double?

    init(_ cabinet: Cabinet) {
        self.cabinet = cabinet
        do { glass = try Glass(Screen.width, Screen.height) } catch {
            NSLog("Tall Order: %@", String(describing: error))
            glass = nil
        }
        super.init(frame: .zero)
        metal.device = glass?.device
        metal.pixelFormat = Glass.format
        metal.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        metal.framebufferOnly = true
        layer = metal
        wantsLayer = true
        layerContentsRedrawPolicy = .never
    }

    required init?(coder: NSCoder) { fatalError("made in code only") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        let link = displayLink(target: Ticker(self), selector: #selector(Ticker.tick))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// A display link holds on to its target, so it gets this rather than the view.
    private final class Ticker: NSObject {
        weak var view: TubeView?
        init(_ view: TubeView) { self.view = view }
        @objc func tick() { view?.frameDue() }
    }

    private func frameDue() {
        let now = CACurrentMediaTime()
        cabinet.tick(min(0.1, now - (last ?? now)))
        last = now
        cabinet.game.draw(on: screen)
        let scale = window?.backingScaleFactor ?? 2
        metal.contentsScale = scale
        let size = CGSize(width: max(1, (bounds.width * scale).rounded()), height: max(1, (bounds.height * scale).rounded()))
        if metal.drawableSize != size { metal.drawableSize = size }
        guard let glass, let drawable = metal.nextDrawable() else { return }
        glass.show(screen, tube: cabinet.tube, on: drawable)
    }
}

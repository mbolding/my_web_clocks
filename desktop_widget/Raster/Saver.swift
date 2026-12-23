// Raster Time, a screen saver in the manner of the Amiga and PC demos: nine parts (stars,
// copper bars and a scroller, plasma, a tunnel, a rotozoomer, metaballs, a glass solid, a
// twister, and the time on fire) that change from one to the next for as long as it's left on.
//
// macOS runs savers like this one as plug-ins inside its own legacyScreenSaver process, and
// since Sonoma that process has two faults to work round:
//
//   - It often never calls stopAnimation when the saver is dismissed, and keeps the old view
//     while making a new one next time, so savers pile up, all drawing where nobody can see.
//     So this one also stops at the system's "will stop" announcement, draws only when its
//     window's display asks for a frame, and gives way to a newer copy on the same screen.
//   - It never quits. Once nothing has been drawn for a minute after a stop, this ends it;
//     macOS starts a fresh one when it next needs it.

import AppKit
import Metal
import QuartzCore
import ScreenSaver

@objc(RasterTimeView)
final class RasterTimeView: ScreenSaverView {
    private static let views = NSHashTable<RasterTimeView>.weakObjects()
    private static var count = 0

    private let serial: Int
    private var renderer: Renderer?
    private var show: Show?
    private var settings = Settings()
    private var words: (texture: MTLTexture, lengths: SIMD4<Float>)?
    private var lines: [String] = []
    private var link: CADisplayLink?
    private var running = false
    private var clock = 0.0
    private var lastFrame = 0.0

    /// The little preview in System Settings. macOS 26 can say isPreview wrongly, so go by
    /// the size as well.
    private var small: Bool { isPreview || bounds.width < 600 }

    override init?(frame: NSRect, isPreview: Bool) {
        Self.count += 1
        serial = Self.count
        super.init(frame: frame, isPreview: isPreview)
        setUp()
    }

    required init?(coder: NSCoder) {
        Self.count += 1
        serial = Self.count
        super.init(coder: coder)
        setUp()
    }

    deinit {
        link?.invalidate()
        DistributedNotificationCenter.default().removeObserver(self)
    }

    private func setUp() {
        animationTimeInterval = 1.0 / 30
        wantsLayer = true
        layerContentsRedrawPolicy = .never
        Self.views.add(self)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(saverWillStop),
                                                            name: Notification.Name("com.apple.screensaver.willstop"), object: nil,
                                                            suspensionBehavior: .deliverImmediately)
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(settingsChanged), name: Settings.changed, object: nil,
                                                            suspensionBehavior: .deliverImmediately)
        // Compiling the shader takes a moment; the screen stays black until it's ready.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Result { try Renderer.shared() }
            DispatchQueue.main.async {
                switch result {
                case .success(let renderer):
                    self?.renderer = renderer
                    self?.metalLayer?.device = renderer.device
                case .failure(let error):
                    NSLog("Raster Time: %@", String(describing: error))
                }
            }
        }
    }

    // MARK: The layer

    private var metalLayer: CAMetalLayer? { layer as? CAMetalLayer }

    override func makeBackingLayer() -> CALayer {
        let layer = CAMetalLayer()
        layer.pixelFormat = Renderer.format
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.isOpaque = true
        layer.backgroundColor = .black
        layer.contentsGravity = .resize
        return layer
    }

    /// Full resolution up to 1440 lines. Past that it's drawn at 1440 and scaled up, which
    /// can't be seen in pictures like these and spares the GPU on a 5K or 6K display.
    private func sizeLayer() {
        guard let metalLayer, bounds.width > 0, bounds.height > 0 else { return }
        let scale = min(window?.backingScaleFactor ?? 2, 1440 / bounds.height)
        let size = CGSize(width: max(1, (bounds.width * scale).rounded()), height: max(1, (bounds.height * scale).rounded()))
        if metalLayer.drawableSize != size { metalLayer.drawableSize = size }
    }

    // MARK: Starting and stopping

    override func startAnimation() {
        super.startAnimation()
        begin()
    }

    override func stopAnimation() {
        super.stopAnimation()
        end()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // The display link belongs to the window it was made in.
        if window == nil { dropLink() } else if running { makeLink() }
    }

    private func begin() {
        guard !running else { return }
        running = true
        settings = .load()
        show = nil
        lastFrame = 0
        makeLink()
    }

    private func end() {
        guard running else { return }
        running = false
        dropLink()
        show = nil
        words = nil
        lines = []
    }

    @objc private func saverWillStop() {
        // The preview in System Settings carries on; it isn't what is stopping.
        guard !small else { return }
        end()
        Self.quitHostWhenIdle()
    }

    /// Starts the show again with the new settings.
    @objc private func settingsChanged() {
        guard running else { return }
        end()
        begin()
    }

    private func makeLink() {
        dropLink()
        guard window != nil else { return }
        let link = displayLink(target: Ticker(self), selector: #selector(Ticker.tick))
        let rate: Float = ProcessInfo.processInfo.isLowPowerModeEnabled ? 30 : 60
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 24, maximum: rate, preferred: rate)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    private func dropLink() {
        link?.invalidate()
        link = nil
    }

    /// A display link holds on to its target, so it gets this rather than the view.
    private final class Ticker: NSObject {
        weak var view: RasterTimeView?
        init(_ view: RasterTimeView) { self.view = view }
        @objc func tick() { view?.drawFrame() }
    }

    /// Ends the legacyScreenSaver process a minute after a stop, if no copy has drawn anything
    /// for a while by then. Does nothing in any other program that loads the saver.
    private static func quitHostWhenIdle() {
        guard ProcessInfo.processInfo.processName.contains("legacyScreenSaver") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) {
            let now = CACurrentMediaTime()
            if views.allObjects.allSatisfy({ now - $0.lastFrame > 10 }) { exit(0) }
        }
    }

    // MARK: Drawing

    /// The framework's own timer: only a fallback, for a window that is showing but whose
    /// display link isn't running.
    override func animateOneFrame() {
        guard running, window?.occlusionState.contains(.visible) == true,
              CACurrentMediaTime() - lastFrame > 0.25 else { return }
        drawFrame()
    }

    override func draw(_ rect: NSRect) {}

    private func drawFrame() {
        guard running, let renderer, let metalLayer else { return }
        if show == nil { giveWay() }
        guard running else { return }
        sizeLayer()
        guard let drawable = metalLayer.nextDrawable() else { return }

        let now = CACurrentMediaTime()
        let show = self.show ?? Show(aspect: bounds.width / max(1, bounds.height), settings: settings)
        if self.show == nil {
            self.show = show
            clock = 0
        } else {
            // A stall pauses the show rather than skipping ahead.
            clock += min(now - lastFrame, 0.1)
        }
        lastFrame = now

        var uniforms = show.uniforms(at: clock)
        let lines = [Show.title, settings.time ? Words.time() : "", show.message]
        if words == nil || lines != self.lines {
            words = renderer.texture(for: lines)
            self.lines = lines
        }
        guard let words else { return }
        uniforms.words = words.lengths
        renderer.draw(uniforms, words: words.texture, into: drawable.texture, presenting: drawable)
    }

    /// Only the newest full-size copy on each screen draws.
    private func giveWay() {
        guard !small, let screen = window?.screen else { return }
        for other in Self.views.allObjects where other !== self && other.running && !other.small && other.window?.screen == screen {
            if other.serial < serial { other.end() } else { return end() }
        }
    }

    // MARK: Stills

    /// A picture of one part, for Shared/SaverHost.swift, which finds this by name. Takes
    /// part, seconds, width and height.
    @objc(stillWith:) static func still(with options: NSDictionary) -> NSImage? {
        func number(_ key: String, _ fallback: Double) -> Double { (options[key] as? NSNumber)?.doubleValue ?? fallback }
        let width = Int(number("width", 960)), height = Int(number("height", 600))
        guard let part = Part(rawValue: Int(number("part", 0))) else { return nil }
        do {
            return try Renderer.shared().still(of: part, seconds: number("seconds", 8), width: width, height: height)
                .map { NSImage(cgImage: $0, size: NSSize(width: width, height: height)) }
        } catch {
            NSLog("Raster Time: %@", String(describing: error))
            return nil
        }
    }

    // MARK: Settings

    private lazy var settingsWindow = SettingsWindow()

    override var hasConfigureSheet: Bool { true }
    override var configureSheet: NSWindow? {
        // One window, kept as long as the view is, since the host may not hold on to it.
        if !settingsWindow.isVisible { settingsWindow.fill() }
        return settingsWindow
    }
}

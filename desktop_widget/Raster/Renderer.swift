// Draws the show with Metal: one full-screen triangle, the shader in Parts.metal and a small
// texture of words. The shader is compiled from source, once in each process.

import AppKit
import Metal
import QuartzCore

final class Renderer {
    private static let gate = NSLock()
    private static var made: Result<Renderer, Error>?

    /// The one renderer, made on first use. Compiling the shader takes a moment, so call this
    /// off the main thread.
    static func shared() throws -> Renderer {
        gate.lock()
        defer { gate.unlock() }
        let result = made ?? Result { try Renderer() }
        made = result
        return try result.get()
    }

    static let format = MTLPixelFormat.bgra8Unorm

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let letters: Letters

    private struct Trouble: LocalizedError {
        var errorDescription: String?
    }

    private init() throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            throw Trouble(errorDescription: "This Mac has no Metal device to draw with")
        }
        let bundle = Bundle(for: Renderer.self)
        guard let shader = bundle.url(forResource: "Parts", withExtension: "metal"),
              let font = bundle.url(forResource: "Letters", withExtension: "txt") else {
            throw Trouble(errorDescription: "Parts.metal or Letters.txt is missing from \(bundle.bundlePath)")
        }
        let library = try device.makeLibrary(source: String(contentsOf: shader, encoding: .utf8), options: nil)
        let description = MTLRenderPipelineDescriptor()
        description.vertexFunction = library.makeFunction(name: "corner")
        description.fragmentFunction = library.makeFunction(name: "frame")
        description.colorAttachments[0].pixelFormat = Self.format
        pipeline = try device.makeRenderPipelineState(descriptor: description)
        letters = Letters(text: try String(contentsOf: font, encoding: .utf8))
        self.device = device
        self.queue = queue
    }

    /// A line of words for each of the title, the time and the scroller's message, as a texture.
    func texture(for lines: [String]) -> (texture: MTLTexture, lengths: SIMD4<Float>)? {
        let words = Words(lines: lines, letters: letters)
        let description = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: words.width,
                                                                   height: words.height, mipmapped: false)
        guard let texture = device.makeTexture(descriptor: description) else { return nil }
        texture.replace(region: MTLRegionMake2D(0, 0, words.width, words.height), mipmapLevel: 0,
                        withBytes: words.bytes, bytesPerRow: words.width)
        return (texture, words.lengths)
    }

    /// Draws a frame into `target`, then shows it if it belongs to a drawable. Returns the
    /// work, for a caller that wants to wait for it.
    @discardableResult
    func draw(_ uniforms: Uniforms, words: MTLTexture, into target: MTLTexture, presenting drawable: CAMetalDrawable? = nil) -> MTLCommandBuffer? {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        var uniforms = uniforms
        uniforms.screen.x = Float(target.width)
        uniforms.screen.y = Float(target.height)
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.setFragmentTexture(words, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        if let drawable { commands.present(drawable) }
        commands.commit()
        return commands
    }

    /// A still of one part, for the thumbnail in System Settings and for checking the parts.
    func still(of part: Part, seconds: Double, width: Int, height: Int) -> CGImage? {
        let description = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.format, width: width, height: height, mipmapped: false)
        description.usage = .renderTarget
        description.storageMode = .shared
        let show = Show(aspect: Double(width) / Double(height), first: part)
        guard let target = device.makeTexture(descriptor: description),
              let words = texture(for: [Show.title, "10:09", show.message]) else { return nil }
        var uniforms = show.uniforms(at: seconds)
        uniforms.times.z = 0.3
        uniforms.words = words.lengths
        draw(uniforms, words: words.texture, into: target)?.waitUntilCompleted()

        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        target.getBytes(&bytes, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        guard let data = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        let layout = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue).union(.byteOrder32Little)
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: layout, provider: data,
                       decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

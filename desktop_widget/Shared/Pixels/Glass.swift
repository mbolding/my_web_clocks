// Glass — puts a game's small screen up at the size of the window, through the shader in
// its Resources/Tube.metal, which can make it look like an old monitor. The shader is compiled
// when the game starts, since the command-line tools have no Metal compiler.

import Metal
import QuartzCore

final class Glass {
    static let format = MTLPixelFormat.bgra8Unorm
    let device: MTLDevice
    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    /// Three pictures, so that one is never written while the last is still being shown.
    private let pictures: [MTLTexture]
    private let free = DispatchSemaphore(value: 3)
    private var next = 0

    private struct Trouble: LocalizedError { var errorDescription: String? }

    init(_ width: Int, _ height: Int) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue(),
              let shader = Bundle.main.url(forResource: "Tube", withExtension: "metal") else {
            throw Trouble(errorDescription: "no Metal device, or Tube.metal is missing")
        }
        let library = try device.makeLibrary(source: String(contentsOf: shader, encoding: .utf8), options: nil)
        let plan = MTLRenderPipelineDescriptor()
        plan.vertexFunction = library.makeFunction(name: "corner")
        plan.fragmentFunction = library.makeFunction(name: "glass")
        plan.colorAttachments[0].pixelFormat = Glass.format
        pipeline = try device.makeRenderPipelineState(descriptor: plan)
        let kind = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Glass.format, width: width,
                                                            height: height, mipmapped: false)
        pictures = (0..<3).compactMap { _ in device.makeTexture(descriptor: kind) }
        guard pictures.count == 3 else { throw Trouble(errorDescription: "no room for the picture") }
        (self.device, self.queue) = (device, queue)
    }

    func show(_ screen: Screen, tube: Bool, on drawable: CAMetalDrawable) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { return }
        free.wait()
        let picture = pictures[next]
        next = (next + 1) % 3
        picture.replace(region: MTLRegionMake2D(0, 0, screen.width, screen.height), mipmapLevel: 0,
                        withBytes: screen.pixels, bytesPerRow: screen.width * MemoryLayout<Ink>.stride)
        var about = SIMD4<Float>(Float(drawable.texture.width), Float(drawable.texture.height), tube ? 1 : 0, 0)
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&about, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
        encoder.setFragmentTexture(picture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        commands.addCompletedHandler { [free] _ in free.signal() }
        commands.present(drawable)
        commands.commit()
    }
}

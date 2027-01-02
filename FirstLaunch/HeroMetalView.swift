import SwiftUI
import MetalKit
import simd

/// Personnage 3D rendu en Metal : volumes paramétrés par la taille et la musculature.
/// Pas d'image, pas de sprite : de la géométrie, éclairée en temps réel.
struct HeroMetalView: PlatformRepresentable {
    var hero: HeroProfile

    func makeCoordinator() -> Coordinator { Coordinator() }

    #if os(macOS)
    func makeNSView(context: Context) -> MTKView { makeMetalView(context: context) }
    func updateNSView(_ view: MTKView, context: Context) { updateMetalView(view, context: context) }
#else
    func makeUIView(context: Context) -> MTKView { makeMetalView(context: context) }
    func updateUIView(_ view: MTKView, context: Context) { updateMetalView(view, context: context) }
#endif
    private func makeMetalView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.07, green: 0.06, blue: 0.05, alpha: 1)
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        view.preferredFramesPerSecond = 60
        context.coordinator.setup(view: view)
        view.delegate = context.coordinator
        #if os(macOS)
        let pan = NSPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePanMac(_:)))
        #else
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        #endif
        view.addGestureRecognizer(pan)
        return view
    }

    private func updateMetalView(_ view: MTKView, context: Context) {
        context.coordinator.hero = hero
    }

    final class Coordinator: NSObject, MTKViewDelegate {
        var hero = HeroProfile()
        private var queue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var depthState: MTLDepthStencilState?
        private var angle: Float = 0.4
        private var time: Float = 0

        func setup(view: MTKView) {
            guard let device = view.device else { return }
            queue = device.makeCommandQueue()

            let source = """
            #include <metal_stdlib>
            using namespace metal;
            struct Uniforms { float4x4 mvp; float4 color; float4 lightDir; };
            struct VertexIn { float3 position [[attribute(0)]]; float3 normal [[attribute(1)]]; };
            struct VertexOut { float4 position [[position]]; float3 normal; float4 color; };
            vertex VertexOut vertexMain(VertexIn in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
                VertexOut out;
                out.position = u.mvp * float4(in.position, 1.0);
                out.normal = in.normal;
                out.color = u.color;
                return out;
            }
            fragment float4 fragmentMain(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
                float3 n = normalize(in.normal);
                float diff = max(dot(n, normalize(u.lightDir.xyz)), 0.0);
                float shade = 0.32 + 0.68 * diff;
                return float4(in.color.rgb * shade, 1.0);
            }
            """
            guard let library = try? device.makeLibrary(source: source, options: nil) else { return }
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "vertexMain")
            descriptor.fragmentFunction = library.makeFunction(name: "fragmentMain")
            descriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat
            descriptor.depthAttachmentPixelFormat = view.depthStencilPixelFormat
            let vertexDescriptor = MTLVertexDescriptor()
            vertexDescriptor.attributes[0].format = .float3
            vertexDescriptor.attributes[0].offset = 0
            vertexDescriptor.attributes[0].bufferIndex = 0
            vertexDescriptor.attributes[1].format = .float3
            vertexDescriptor.attributes[1].offset = MemoryLayout<Float>.size * 3
            vertexDescriptor.attributes[1].bufferIndex = 0
            vertexDescriptor.layouts[0].stride = MemoryLayout<Float>.size * 6
            descriptor.vertexDescriptor = vertexDescriptor
            pipeline = try? device.makeRenderPipelineState(descriptor: descriptor)

            let depthDescriptor = MTLDepthStencilDescriptor()
            depthDescriptor.depthCompareFunction = .less
            depthDescriptor.isDepthWriteEnabled = true
            depthState = device.makeDepthStencilState(descriptor: depthDescriptor)
        }

        #if os(macOS)
        @objc func handlePanMac(_ gesture: NSPanGestureRecognizer) {
            angle += Float(gesture.translation(in: gesture.view).x) * 0.006
            gesture.setTranslation(.zero, in: gesture.view)
        }
        #else
        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            angle += Float(gesture.translation(in: gesture.view).x) * 0.0006
            gesture.setTranslation(.zero, in: gesture.view)
        }
        #endif

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let drawable = view.currentDrawable,
                  let pass = view.currentRenderPassDescriptor,
                  let queue, let pipeline, let depthState,
                  let buffer = queue.makeCommandBuffer(),
                  let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
            time += 1.0 / 60.0
            encoder.setRenderPipelineState(pipeline)
            encoder.setDepthStencilState(depthState)

            let aspect = Float(view.drawableSize.width / max(view.drawableSize.height, 1))
            let projection = Self.perspective(fovY: 0.7, aspect: aspect, near: 0.1, far: 50)
            let viewMatrix = Self.translation(0, -1.05, -4.6) * Self.rotationY(angle + sin(time * 0.35) * 0.08)
            let base = projection * viewMatrix

            let muscle = Float(hero.muscle)
            let heightScale = Float((hero.heightCm - 150) / 55)
            let accent = Self.colorComponents(hero.accent)
            let skin = SIMD4<Float>(0.78, 0.58, 0.44, 1)
            let cloth = SIMD4<Float>(accent.x * 0.55, accent.y * 0.55, accent.z * 0.55, 1)
            let breathe = 1 + sin(time * 1.6) * 0.012

            // Tête
            drawSphere(encoder: encoder, device: view.device!, center: SIMD3(0, 1.72 + heightScale * 0.22, 0),
                       radius: SIMD3(0.21, 0.25, 0.22), color: skin, base: base)
            // Torse : trapèzes, pectoraux, abdomen — largeur pilotée par la musculature
            let torsoW = 0.34 + muscle * 0.30
            drawSphere(encoder: encoder, device: view.device!, center: SIMD3(0, 1.28 + heightScale * 0.16, 0),
                       radius: SIMD3(torsoW * breathe, 0.34, 0.20 + muscle * 0.08), color: cloth, base: base)
            drawSphere(encoder: encoder, device: view.device!, center: SIMD3(0, 0.92 + heightScale * 0.10, 0),
                       radius: SIMD3(torsoW * 0.72, 0.30, 0.17), color: cloth, base: base)
            // Bras : épaules, biceps, avant-bras
            for side: Float in [-1, 1] {
                let shoulderX = side * (torsoW + 0.10)
                drawSphere(encoder: encoder, device: view.device!, center: SIMD3(shoulderX, 1.42 + heightScale * 0.16, 0),
                           radius: SIMD3(0.13 + muscle * 0.10, 0.15 + muscle * 0.10, 0.14 + muscle * 0.08), color: skin, base: base)
                drawSphere(encoder: encoder, device: view.device!, center: SIMD3(shoulderX + side * 0.07, 1.08 + heightScale * 0.12, 0.02),
                           radius: SIMD3(0.10 + muscle * 0.11, 0.26, 0.10 + muscle * 0.09), color: skin, base: base)
                drawSphere(encoder: encoder, device: view.device!, center: SIMD3(shoulderX + side * 0.10, 0.68 + heightScale * 0.08, 0.04),
                           radius: SIMD3(0.08 + muscle * 0.07, 0.24, 0.08 + muscle * 0.06), color: skin, base: base)
            }
            // Jambes : cuisses et mollets
            for side: Float in [-1, 1] {
                drawSphere(encoder: encoder, device: view.device!, center: SIMD3(side * 0.17, 0.42 + heightScale * 0.05, 0),
                           radius: SIMD3(0.13 + muscle * 0.10, 0.34, 0.14 + muscle * 0.08), color: cloth, base: base)
                drawSphere(encoder: encoder, device: view.device!, center: SIMD3(side * 0.18, -0.08, 0.01),
                           radius: SIMD3(0.09 + muscle * 0.07, 0.30, 0.10 + muscle * 0.06), color: skin, base: base)
            }

            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }

        private struct Uniforms {
            var mvp: simd_float4x4
            var color: SIMD4<Float>
            var lightDir: SIMD4<Float>
        }

        private func drawSphere(encoder: MTLRenderCommandEncoder, device: MTLDevice,
                                center: SIMD3<Float>, radius: SIMD3<Float>,
                                color: SIMD4<Float>, base: simd_float4x4) {
            let vertices = Self.sphereVertices(center: center, radius: radius)
            guard let vertexBuffer = device.makeBuffer(bytes: vertices,
                                                       length: vertices.count * MemoryLayout<Float>.size,
                                                       options: .storageModeShared) else { return }
            var uniforms = Uniforms(mvp: base, color: color, lightDir: SIMD4(0.5, 0.8, 0.6, 0))
            encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.count / 6)
        }

        private static func sphereVertices(center: SIMD3<Float>, radius: SIMD3<Float>) -> [Float] {
            var out: [Float] = []
            let rings = 14, sectors = 20
            func point(_ ring: Int, _ sector: Int) -> (SIMD3<Float>, SIMD3<Float>) {
                let phi = Float(ring) / Float(rings) * .pi
                let theta = Float(sector) / Float(sectors) * 2 * .pi
                let n = SIMD3<Float>(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
                return (center + n * radius, n)
            }
            for ring in 0..<rings {
                for sector in 0..<sectors {
                    let a = point(ring, sector), b = point(ring + 1, sector)
                    let c = point(ring + 1, sector + 1), d = point(ring, sector + 1)
                    for vertex in [a, b, d, b, c, d] {
                        out += [vertex.0.x, vertex.0.y, vertex.0.z, vertex.1.x, vertex.1.y, vertex.1.z]
                    }
                }
            }
            return out
        }

        private static func colorComponents(_ color: Color) -> SIMD4<Float> {
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            #if os(macOS)
            NSColor(color).usingColorSpace(.sRGB)?.getRed(&r, green: &g, blue: &b, alpha: &a)
            #else
            UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
            #endif
            return SIMD4(Float(r), Float(g), Float(b), 1)
        }

        private static func perspective(fovY: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
            let y = 1 / tan(fovY / 2)
            let x = y / aspect
            let z = far / (near - far)
            return simd_float4x4(columns: (
                SIMD4(x, 0, 0, 0),
                SIMD4(0, y, 0, 0),
                SIMD4(0, 0, z, -1),
                SIMD4(0, 0, z * near, 0)
            ))
        }

        private static func translation(_ x: Float, _ y: Float, _ z: Float) -> simd_float4x4 {
            simd_float4x4(columns: (
                SIMD4(1, 0, 0, 0), SIMD4(0, 1, 0, 0), SIMD4(0, 0, 1, 0), SIMD4(x, y, z, 1)
            ))
        }

        private static func rotationY(_ angle: Float) -> simd_float4x4 {
            let c = cos(angle), s = sin(angle)
            return simd_float4x4(columns: (
                SIMD4(c, 0, -s, 0), SIMD4(0, 1, 0, 0), SIMD4(s, 0, c, 0), SIMD4(0, 0, 0, 1)
            ))
        }
    }
}

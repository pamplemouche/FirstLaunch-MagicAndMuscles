import SwiftUI
import MetalKit
import simd

/// Première scène jouable : spawn en first person sur une grande plaque grise.
/// Joystick simple à gauche, gros bouton sauter à droite, même taille.
struct GameView: View {
    var hero: HeroProfile
    @State private var move = SIMD2<Float>(0, 0)
    @State private var jumpPressed = false
    @State private var lookDelta = SIMD2<Float>(0, 0)
    @State private var lastLookTranslation = CGSize.zero
    @State private var controlsVisible = false
    @State private var eyelid: CGFloat = 0

    private let controlSize: CGFloat = 132

    var body: some View {
        ZStack {
            GameMetalView(move: $move, jumpPressed: $jumpPressed, lookDelta: $lookDelta)
                .ignoresSafeArea()

            VStack {
                HStack {
                    Text("PLAQUE D'ESSAI — Nº 001")
                        .font(.system(.caption, design: .monospaced).bold())
                        .foregroundStyle(.white.opacity(0.75))
                    Spacer()
                    Text(hero.name.isEmpty ? "SANS NOM" : hero.name.uppercased())
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                Spacer()
            }

            // Regard : glisser sur la moitié droite de l'écran
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let dx = value.translation.width - lastLookTranslation.width
                            let dy = value.translation.height - lastLookTranslation.height
                            lastLookTranslation = value.translation
                            lookDelta += SIMD2(Float(dx), Float(dy))
                        }
                        .onEnded { _ in lastLookTranslation = .zero }
                )
                .ignoresSafeArea()

            // Paupières : clignements après l'entrée dans le personnage
            VStack(spacing: 0) {
                Color.black.frame(height: eyelid)
                Spacer()
                Color.black.frame(height: eyelid)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack {
                Spacer()
                HStack(alignment: .bottom) {
                    JoystickView(size: controlSize) { vector in
                        move = vector
                    }
                    Spacer()
                    JumpButton(size: controlSize) { pressed in
                        jumpPressed = pressed
                    }
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 34)
            }
            .opacity(controlsVisible ? 1 : 0)
            .allowsHitTesting(controlsVisible)
        }
        .onAppear { runSpawnSequence() }
    }

    /// Sceau (2,8 s) → entrée dans le personnage (1,4 s) → clignements → contrôles.
    private func runSpawnSequence() {
        let blinkStart = 4.3
        for (delay, closed) in [(0.0, true), (0.22, false), (0.55, true), (0.80, false), (1.25, true), (1.55, false)] {
            DispatchQueue.main.asyncAfter(deadline: .now() + blinkStart + delay) {
                withAnimation(.easeInOut(duration: 0.16)) {
                    eyelid = closed ? 460 : 0
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.1) {
            withAnimation(.easeOut(duration: 0.5)) { controlsVisible = true }
        }
    }
}

struct JoystickView: View {
    var size: CGFloat
    var onMove: (SIMD2<Float>) -> Void
    @State private var offset = CGSize.zero

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.10))
                .overlay(Circle().stroke(Color.white.opacity(0.45), lineWidth: 2))
            Circle()
                .fill(Color.white.opacity(0.85))
                .frame(width: size * 0.42, height: size * 0.42)
                .offset(offset)
        }
        .frame(width: size, height: size)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let radius = size / 2 - size * 0.21
                    var dx = value.translation.width
                    var dy = value.translation.height
                    let length = sqrt(dx * dx + dy * dy)
                    if length > radius {
                        dx *= radius / length
                        dy *= radius / length
                    }
                    offset = CGSize(width: dx, height: dy)
                    onMove(SIMD2(Float(dx / (size / 2 - size * 0.21)), Float(-dy / (size / 2 - size * 0.21))))
                }
                .onEnded { _ in
                    offset = .zero
                    onMove(.zero)
                }
        )
    }
}

struct JumpButton: View {
    var size: CGFloat
    var onPress: (Bool) -> Void
    @State private var pressed = false

    var body: some View {
        ZStack {
            Circle()
                .fill(pressed ? Color(red: 0.55, green: 0.10, blue: 0.08) : Color.white.opacity(0.14))
                .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 2))
            Text("SAUTER")
                .font(.system(.headline, design: .monospaced).bold())
                .kerning(2)
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !pressed { pressed = true; onPress(true) }
                }
                .onEnded { _ in
                    pressed = false
                    onPress(false)
                }
        )
    }
}

/// Rendu Metal de la plaque : sol gris quadrillé, bordures, quelques repères de hauteur.
struct GameMetalView: UIViewRepresentable {
    @Binding var move: SIMD2<Float>
    @Binding var jumpPressed: Bool
    @Binding var lookDelta: SIMD2<Float>

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.62, green: 0.68, blue: 0.74, alpha: 1)
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        view.preferredFramesPerSecond = 60
        context.coordinator.setup(view: view)
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.move = move
        context.coordinator.jumpPressed = jumpPressed
        context.coordinator.lookDelta = lookDelta
    }

    final class Coordinator: NSObject, MTKViewDelegate {
        var move = SIMD2<Float>(0, 0)
        var jumpPressed = false
        var lookDelta = SIMD2<Float>(0, 0)

        private var queue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var depthState: MTLDepthStencilState?

        private var position = SIMD3<Float>(0, 1.7, 6)
        private var velocityY: Float = 0
        private var yaw: Float = 0
        private var pitch: Float = 0
        private var lastLook = SIMD2<Float>(0, 0)
        private var wasJumping = false
        private var spawnTime: Float = 0
        private let eyeHeight: Float = 1.7
        private let slabHalf: Float = 30

        func setup(view: MTKView) {
            guard let device = view.device else { return }
            queue = device.makeCommandQueue()
            let source = """
            #include <metal_stdlib>
            using namespace metal;
            struct Uniforms { float4x4 mvp; float4 color; float4 lightDir; };
            struct VertexIn { float3 position [[attribute(0)]]; float3 normal [[attribute(1)]]; };
            struct VertexOut { float4 position [[position]]; float3 normal; float4 color; float3 world; };
            vertex VertexOut vertexMain(VertexIn in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
                VertexOut out;
                out.position = u.mvp * float4(in.position, 1.0);
                out.normal = in.normal;
                out.color = u.color;
                out.world = in.position;
                return out;
            }
            fragment float4 fragmentMain(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
                float3 n = normalize(in.normal);
                float diff = max(dot(n, normalize(u.lightDir.xyz)), 0.0);
                float shade = 0.45 + 0.55 * diff;
                float grid = 1.0;
                if (n.y > 0.9) {
                    float2 g = abs(fract(in.world.xz) - 0.5);
                    float line = smoothstep(0.46, 0.5, max(g.x, g.y));
                    grid = 1.0 - line * 0.35;
                }
                return float4(in.color.rgb * shade * grid, 1.0);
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

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            stepPhysics()
            guard let drawable = view.currentDrawable,
                  let pass = view.currentRenderPassDescriptor,
                  let queue, let pipeline, let depthState, let device = view.device,
                  let buffer = queue.makeCommandBuffer(),
                  let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
            encoder.setRenderPipelineState(pipeline)
            encoder.setDepthStencilState(depthState)

            let aspect = Float(view.drawableSize.width / max(view.drawableSize.height, 1))
            let projection = Self.perspective(fovY: 1.15, aspect: aspect, near: 0.05, far: 200)
            // Caméra de spawn : au-dessus du sceau, puis descente dans le personnage.
            var camPosition = position
            var camPitch = pitch
            if spawnTime < 2.8 {
                camPosition = SIMD3(0, 8.5, 10.5)
                camPitch = 1.05
            } else if spawnTime < 4.3 {
                let k = Self.smoothstep((spawnTime - 2.8) / 1.5)
                camPosition = SIMD3(0, 8.5 + (eyeHeight - 8.5) * k, 10.5 + (6 - 10.5) * k)
                camPitch = 1.05 * (1 - k)
            }
            let camera = Self.rotationX(camPitch) * Self.rotationY(yaw) * Self.translation(-camPosition.x, -camPosition.y, -camPosition.z)
            let base = projection * camera

            // La grande plaque grise
            drawBox(encoder: encoder, device: device,
                    center: SIMD3(0, -0.5, 0), size: SIMD3(slabHalf * 2, 1, slabHalf * 2),
                    color: SIMD4(0.52, 0.53, 0.55, 1), base: base)
            // Repères : piliers de hauteurs différentes pour juger les déplacements
            let pillars: [(Float, Float, Float)] = [(-6, -6, 2), (6, -6, 3), (-6, 6, 1.2), (6, 6, 4), (0, -12, 2.5), (-12, 0, 1.6), (12, 0, 2.2)]
            for pillar in pillars {
                drawBox(encoder: encoder, device: device,
                        center: SIMD3(pillar.0, pillar.2 / 2, pillar.1), size: SIMD3(1.4, pillar.2, 1.4),
                        color: SIMD4(0.42, 0.43, 0.46, 1), base: base)
            }
            // Marqueur de spawn, rouge sang
            drawBox(encoder: encoder, device: device,
                    center: SIMD3(0, 0.06, 6), size: SIMD3(1.2, 0.12, 1.2),
                    color: SIMD4(0.55, 0.10, 0.08, 1), base: base)

            drawSeal(encoder: encoder, device: device, base: base)

            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }

        private func stepPhysics() {
            let dt: Float = 1.0 / 60.0
            spawnTime += dt
            if spawnTime < 4.3 { return }
            let lookStep = lookDelta - lastLook
            lastLook = lookDelta
            yaw += lookStep.x * 0.004
            pitch = max(-1.2, min(1.2, pitch + lookStep.y * 0.004))

            let forward = SIMD3<Float>(-sin(yaw), 0, -cos(yaw))
            let right = SIMD3<Float>(-cos(yaw), 0, sin(yaw))
            let speed: Float = 5.2
            position += (right * -move.x + forward * -move.y) * speed * dt
            position.x = max(-slabHalf + 0.4, min(slabHalf - 0.4, position.x))
            position.z = max(-slabHalf + 0.4, min(slabHalf - 0.4, position.z))

            let grounded = position.y <= eyeHeight + 0.001
            if jumpPressed && grounded && !wasJumping {
                velocityY = 5.4
            }
            wasJumping = jumpPressed
            velocityY -= 14.5 * dt
            position.y += velocityY * dt
            if position.y < eyeHeight {
                position.y = eyeHeight
                velocityY = 0
            }
        }

        /// Sceau magique qui se dessine au sol pendant le spawn, puis s'efface.
        private func drawSeal(encoder: MTLRenderCommandEncoder, device: MTLDevice, base: simd_float4x4) {
            let drawProgress = min(spawnTime / 2.8, 1)
            let fade: Float = spawnTime < 4.3 ? 1 : max(0, 1 - (spawnTime - 4.3) / 1.2)
            if fade <= 0 { return }
            let center = SIMD3<Float>(0, 0.03, 6)
            let glow = SIMD4<Float>(0.95 * fade, 0.42 * fade, 0.10 * fade, 1)

            // Deux anneaux concentriques, dessinés segment par segment
            for (radius, width) in [(Float(2.2), Float(0.09)), (Float(1.75), Float(0.05))] {
                let segments = 72
                let visible = Int(Float(segments) * drawProgress)
                for i in 0..<visible {
                    let a0 = Float(i) / Float(segments) * 2 * .pi
                    let mid = a0 + .pi / Float(segments)
                    let pos = center + SIMD3(cos(mid) * radius, 0, sin(mid) * radius)
                    let segLen = 2 * .pi * radius / Float(segments) + 0.02
                    drawBox(encoder: encoder, device: device, center: pos,
                            size: SIMD3(segLen, 0.03, width), color: glow, base: base, rotationY: -mid)
                }
            }
            // Étoile à cinq branches, tracée après les anneaux
            let starProgress = max(0, min(1, (drawProgress - 0.45) / 0.55))
            if starProgress > 0 {
                var points: [SIMD3<Float>] = []
                for i in 0..<5 {
                    let angle = Float(i) * 4 * .pi / 5 - .pi / 2
                    points.append(center + SIMD3(cos(angle) * 1.7, 0, sin(angle) * 1.7))
                }
                for i in 0..<5 {
                    let from = points[i]
                    let to = points[(i + 1) % 5]
                    let steps = 26
                    let visible = Int(Float(steps) * starProgress)
                    for s in 0..<visible {
                        let k = Float(s) / Float(steps)
                        let pos = from + (to - from) * k
                        drawBox(encoder: encoder, device: device, center: pos,
                                size: SIMD3(0.11, 0.03, 0.11), color: glow, base: base)
                    }
                }
            }
        }

        private static func smoothstep(_ x: Float) -> Float {
            let c = max(0, min(1, x))
            return c * c * (3 - 2 * c)
        }

        private struct Uniforms {
            var mvp: simd_float4x4
            var color: SIMD4<Float>
            var lightDir: SIMD4<Float>
        }

        private func drawBox(encoder: MTLRenderCommandEncoder, device: MTLDevice,
                             center: SIMD3<Float>, size: SIMD3<Float>,
                             color: SIMD4<Float>, base: simd_float4x4, rotationY: Float = 0) {
            var vertices = Self.boxVertices(center: center, size: size)
            if rotationY != 0 {
                let c = cos(rotationY), s = sin(rotationY)
                for i in stride(from: 0, to: vertices.count, by: 6) {
                    let dx = vertices[i] - center.x
                    let dz = vertices[i + 2] - center.z
                    vertices[i] = center.x + dx * c + dz * s
                    vertices[i + 2] = center.z - dx * s + dz * c
                }
            }
            guard let vertexBuffer = device.makeBuffer(bytes: vertices,
                                                       length: vertices.count * MemoryLayout<Float>.size,
                                                       options: .storageModeShared) else { return }
            var uniforms = Uniforms(mvp: base, color: color, lightDir: SIMD4(0.5, 0.9, 0.4, 0))
            encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.count / 6)
        }

        private static func boxVertices(center: SIMD3<Float>, size: SIMD3<Float>) -> [Float] {
            let h = size / 2
            let faces: [(SIMD3<Float>, [SIMD3<Float>])] = [
                (SIMD3(0, 1, 0), [SIMD3(-1, 1, -1), SIMD3(-1, 1, 1), SIMD3(1, 1, 1), SIMD3(1, 1, -1)]),
                (SIMD3(0, -1, 0), [SIMD3(-1, -1, 1), SIMD3(-1, -1, -1), SIMD3(1, -1, -1), SIMD3(1, -1, 1)]),
                (SIMD3(0, 0, 1), [SIMD3(-1, -1, 1), SIMD3(1, -1, 1), SIMD3(1, 1, 1), SIMD3(-1, 1, 1)]),
                (SIMD3(0, 0, -1), [SIMD3(1, -1, -1), SIMD3(-1, -1, -1), SIMD3(-1, 1, -1), SIMD3(1, 1, -1)]),
                (SIMD3(1, 0, 0), [SIMD3(1, -1, 1), SIMD3(1, -1, -1), SIMD3(1, 1, -1), SIMD3(1, 1, 1)]),
                (SIMD3(-1, 0, 0), [SIMD3(-1, -1, -1), SIMD3(-1, -1, 1), SIMD3(-1, 1, 1), SIMD3(-1, 1, -1)])
            ]
            var out: [Float] = []
            for (normal, corners) in faces {
                let points = corners.map { center + $0 * h }
                for point in [points[0], points[1], points[2], points[0], points[2], points[3]] {
                    out += [point.x, point.y, point.z, normal.x, normal.y, normal.z]
                }
            }
            return out
        }

        private static func perspective(fovY: Float, aspect: Float, near: Float, far: Float) -> simd_float4x4 {
            let y = 1 / tan(fovY / 2)
            let x = y / aspect
            let z = far / (near - far)
            return simd_float4x4(columns: (
                SIMD4(x, 0, 0, 0), SIMD4(0, y, 0, 0), SIMD4(0, 0, z, -1), SIMD4(0, 0, z * near, 0)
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

        private static func rotationX(_ angle: Float) -> simd_float4x4 {
            let c = cos(angle), s = sin(angle)
            return simd_float4x4(columns: (
                SIMD4(1, 0, 0, 0), SIMD4(0, c, s, 0), SIMD4(0, -s, c, 0), SIMD4(0, 0, 0, 1)
            ))
        }
    }
}

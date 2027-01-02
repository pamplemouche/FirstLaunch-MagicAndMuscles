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
    @State private var adminOpen = false
    @State private var deathCounter = 0
    @State private var teleportCounter = 0
    @State private var flyMode = false
    @State private var speedBoost = false
    @State private var eyelid: CGFloat = 0

    private let controlSize: CGFloat = 132

    var body: some View {
        ZStack {
            GameMetalView(move: $move, jumpPressed: $jumpPressed, lookDelta: $lookDelta,
                          deathCounter: deathCounter, teleportCounter: teleportCounter,
                          flyMode: flyMode, speedBoost: speedBoost)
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

            if controlsVisible {
                VStack {
                    HStack {
                        Spacer()
                        Button(adminOpen ? "ADMIN ✕" : "ADMIN") { adminOpen.toggle() }
                            .font(.system(.caption, design: .monospaced).bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Color.black.opacity(0.55))
                    }
                    .padding(.horizontal, 16).padding(.top, 44)
                    if adminOpen {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("MOD MENU — MAÎTRE ABSOLU")
                                .font(.system(.caption, design: .monospaced).bold())
                                .foregroundStyle(Color(red: 0.91, green: 0.85, blue: 0.70))
                            adminButton("Simuler une mort") {
                                deathCounter += 1
                                controlsVisible = false
                                runSpawnSequence()
                            }
                            adminButton("Téléporter au spawn") { teleportCounter += 1 }
                            adminButton(flyMode ? "Vol : ACTIVÉ" : "Vol : désactivé") { flyMode.toggle() }
                            adminButton(speedBoost ? "Vitesse x3 : ACTIVÉE" : "Vitesse x3 : désactivée") { speedBoost.toggle() }
                        }
                        .padding(14)
                        .background(Color.black.opacity(0.72))
                        .padding(.horizontal, 16)
                    }
                    Spacer()
                }
            }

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

    private func adminButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 9).padding(.horizontal, 10)
                .background(Color.white.opacity(0.12))
        }
        .buttonStyle(.plain)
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

/// Monde immense streamé en chunks, méthode VoxelMouche à l'échelle Genshin :
/// terrain déterministe généré autour du joueur, jamais tout chargé en même temps.
struct GameMetalView: UIViewRepresentable {
    @Binding var move: SIMD2<Float>
    @Binding var jumpPressed: Bool
    @Binding var lookDelta: SIMD2<Float>
    var deathCounter: Int
    var teleportCounter: Int
    var flyMode: Bool
    var speedBoost: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView()
        view.device = MTLCreateSystemDefaultDevice()
        view.clearColor = MTLClearColor(red: 0.62, green: 0.74, blue: 0.86, alpha: 1)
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
        context.coordinator.deathCounter = deathCounter
        context.coordinator.teleportCounter = teleportCounter
        context.coordinator.flyMode = flyMode
        context.coordinator.speedBoost = speedBoost
    }

    final class Coordinator: NSObject, MTKViewDelegate {
        var move = SIMD2<Float>(0, 0)
        var jumpPressed = false
        var lookDelta = SIMD2<Float>(0, 0)
        var deathCounter = 0
        var teleportCounter = 0
        var flyMode = false
        var speedBoost = false
        private var seenDeaths = 0
        private var seenTeleports = 0

        private var queue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var depthState: MTLDepthStencilState?
        private var chunkBuffers: [String: (buffer: MTLBuffer, count: Int)] = [:]

        private var position = SIMD3<Float>(0, 1.7, 6)
        private var velocityY: Float = 0
        private var yaw: Float = 0
        private var pitch: Float = 0
        private var lastLook = SIMD2<Float>(0, 0)
        private var wasJumping = false
        private var spawnTime: Float = 0
        private let eyeHeight: Float = 1.7
        private let worldHalf: Float = 3000
        private let chunkSize: Float = 64
        private let chunkRadius = 1

        func setup(view: MTKView) {
            guard let device = view.device else { return }
            queue = device.makeCommandQueue()
            let source = """
            #include <metal_stdlib>
            using namespace metal;
            struct Uniforms { float4x4 mvp; float4 lightDir; float4 fog; };
            struct VertexIn { float3 position [[attribute(0)]]; float3 normal [[attribute(1)]]; float3 color [[attribute(2)]]; };
            struct VertexOut { float4 position [[position]]; float3 normal; float3 color; float depth; };
            vertex VertexOut vertexMain(VertexIn in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
                VertexOut out;
                out.position = u.mvp * float4(in.position, 1.0);
                out.normal = in.normal;
                out.color = in.color;
                out.depth = out.position.w;
                return out;
            }
            fragment float4 fragmentMain(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
                float3 n = normalize(in.normal);
                float diff = max(dot(n, normalize(u.lightDir.xyz)), 0.0);
                float shade = 0.42 + 0.58 * diff;
                float3 col = in.color * shade;
                float fogK = clamp((in.depth - u.fog.x) / (u.fog.y - u.fog.x), 0.0, 1.0);
                col = mix(col, u.fog.z == 0.0 ? col : float3(0.62, 0.74, 0.86), fogK * 0.85);
                return float4(col, 1.0);
            }
            """
            guard let library = try? device.makeLibrary(source: source, options: nil) else { return }
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "vertexMain")
            descriptor.fragmentFunction = library.makeFunction(name: "fragmentMain")
            descriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat
            descriptor.depthAttachmentPixelFormat = view.depthStencilPixelFormat
            let vertexDescriptor = MTLVertexDescriptor()
            for index in 0..<3 {
                vertexDescriptor.attributes[index].format = .float3
                vertexDescriptor.attributes[index].offset = MemoryLayout<Float>.size * 3 * index
                vertexDescriptor.attributes[index].bufferIndex = 0
            }
            vertexDescriptor.layouts[0].stride = MemoryLayout<Float>.size * 9
            descriptor.vertexDescriptor = vertexDescriptor
            pipeline = try? device.makeRenderPipelineState(descriptor: descriptor)
            let depthDescriptor = MTLDepthStencilDescriptor()
            depthDescriptor.depthCompareFunction = .less
            depthDescriptor.isDepthWriteEnabled = true
            depthState = device.makeDepthStencilState(descriptor: depthDescriptor)
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        // MARK: - Terrain déterministe

        static func hash(_ x: Int, _ z: Int) -> Float {
            var h = UInt32(bitPattern: Int32(x &* 374761393 &+ z &* 668265263))
            h = (h ^ (h >> 13)) &* 1274126177
            return Float(h ^ (h >> 16)) / Float(UInt32.max)
        }

        static func noise(_ x: Float, _ z: Float) -> Float {
            let xi = Int(floor(x)), zi = Int(floor(z))
            let xf = x - Float(xi), zf = z - Float(zi)
            let u = xf * xf * (3 - 2 * xf), v = zf * zf * (3 - 2 * zf)
            let a = hash(xi, zi), b = hash(xi + 1, zi), c = hash(xi, zi + 1), d = hash(xi + 1, zi + 1)
            return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v
        }

        static func height(_ x: Float, _ z: Float) -> Float {
            var h: Float = 0
            h += noise(x / 420, z / 420) * 90
            h += noise(x / 160, z / 160) * 34
            h += noise(x / 55, z / 55) * 9
            h += noise(x / 16, z / 16) * 1.6
            h -= 46
            // Plaine d'accueil aplanie autour du spawn et du sceau
            let distSpawn = sqrt(x * x + (z - 6) * (z - 6))
            let flatten = smoothstep(min(max((distSpawn - 26) / 90, 0), 1))
            return h * flatten
        }

        static func smoothstep(_ x: Float) -> Float {
            let c = max(0, min(1, x))
            return c * c * (3 - 2 * c)
        }

        static func terrainColor(height: Float, slope: Float) -> SIMD3<Float> {
            if height < 0.4 { return SIMD3(0.76, 0.70, 0.52) }
            if slope > 0.55 { return SIMD3(0.45, 0.44, 0.46) }
            if height > 52 { return SIMD3(0.92, 0.94, 0.97) }
            if height > 30 { return SIMD3(0.38, 0.48, 0.34) }
            return SIMD3(0.32, 0.55, 0.28)
        }

        private func chunkVertices(cx: Int, cz: Int) -> [Float] {
            var out: [Float] = []
            let cells = 16
            let step = chunkSize / Float(cells)
            let originX = Float(cx) * chunkSize
            let originZ = Float(cz) * chunkSize
            // Hauteurs calculées une seule fois sur la grille du chunk
            var heights: [[Float]] = []
            for i in 0...cells {
                var row: [Float] = []
                for j in 0...cells {
                    row.append(Self.height(originX + Float(i) * step, originZ + Float(j) * step))
                }
                heights.append(row)
            }
            func vertex(_ i: Int, _ j: Int) -> [Float] {
                let x = originX + Float(i) * step
                let z = originZ + Float(j) * step
                let h = heights[i][j]
                let hx = heights[min(i + 1, cells)][j] - heights[max(i - 1, 0)][j]
                let hz = heights[i][min(j + 1, cells)] - heights[i][max(j - 1, 0)]
                var normal = SIMD3<Float>(-hx / (2 * step), 1, -hz / (2 * step))
                normal = simd_normalize(normal)
                let color = Self.terrainColor(height: h, slope: 1 - normal.y)
                return [x, h, z, normal.x, normal.y, normal.z, color.x, color.y, color.z]
            }
            for i in 0..<cells {
                for j in 0..<cells {
                    let a = vertex(i, j), b = vertex(i + 1, j)
                    let c = vertex(i + 1, j + 1), d = vertex(i, j + 1)
                    out += a + d + b + b + d + c
                }
            }
            // Arbres et rochers déterministes du chunk
            for n in 0..<8 {
                let rx = originX + Self.hash(cx * 131 + n, cz * 17) * chunkSize
                let rz = originZ + Self.hash(cx * 17, cz * 131 + n) * chunkSize
                let h = Self.height(rx, rz)
                if h < 0.6 || h > 34 { continue }
                if sqrt(rx * rx + (rz - 6) * (rz - 6)) < 20 { continue }
                if Self.hash(n, cx + cz) < 0.72 {
                    out += Self.boxVertices(center: SIMD3(rx, h + 1.1, rz), size: SIMD3(0.45, 2.2, 0.45),
                                            color: SIMD3(0.36, 0.24, 0.15))
                    out += Self.boxVertices(center: SIMD3(rx, h + 3.4, rz), size: SIMD3(2.4, 2.8, 2.4),
                                            color: SIMD3(0.16, 0.38, 0.18))
                } else {
                    out += Self.boxVertices(center: SIMD3(rx, h + 0.5, rz), size: SIMD3(1.6, 1.1, 1.4),
                                            color: SIMD3(0.48, 0.47, 0.49))
                }
            }
            return out
        }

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
            let projection = Self.perspective(fovY: 1.15, aspect: aspect, near: 0.05, far: 900)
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
            var uniforms = Uniforms(mvp: base, lightDir: SIMD4(0.5, 0.9, 0.4, 0), fog: SIMD4(180, 520, 1, 0))
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)

            // Chunks autour du joueur, générés à la demande et mis en cache
            let centerCx = Int(floor(position.x / chunkSize))
            let centerCz = Int(floor(position.z / chunkSize))
            var needed = Set<String>()
            var missing: [(Int, Int, Int)] = []
            for dx in -chunkRadius...chunkRadius {
                for dz in -chunkRadius...chunkRadius {
                    let cx = centerCx + dx, cz = centerCz + dz
                    let key = "\(cx),\(cz)"
                    needed.insert(key)
                    if chunkBuffers[key] == nil {
                        missing.append((dx * dx + dz * dz, cx, cz))
                    }
                }
            }
            for (_, cx, cz) in missing.sorted(by: { $0.0 < $1.0 }).prefix(1) {
                let vertices = chunkVertices(cx: cx, cz: cz)
                if let vertexBuffer = device.makeBuffer(bytes: vertices,
                                                        length: vertices.count * MemoryLayout<Float>.size,
                                                        options: .storageModeShared) {
                    chunkBuffers["\(cx),\(cz)"] = (vertexBuffer, vertices.count / 9)
                }
            }
            for key in needed {
                if let chunk = chunkBuffers[key] {
                    encoder.setVertexBuffer(chunk.buffer, offset: 0, index: 0)
                    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: chunk.count)
                }
            }
            chunkBuffers = chunkBuffers.filter { needed.contains($0.key) }

            // Eau : grand plan au niveau zéro autour du joueur
            drawImmediate(encoder: encoder, device: device,
                          vertices: Self.boxVertices(center: SIMD3(position.x, -0.25, position.z),
                                                     size: SIMD3(900, 0.5, 900),
                                                     color: SIMD3(0.16, 0.42, 0.62)))
            drawSeal(encoder: encoder, device: device)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }

        private func stepPhysics() {
            let dt: Float = 1.0 / 60.0
            if deathCounter != seenDeaths {
                seenDeaths = deathCounter
                position = SIMD3(0, 1.7, 6)
                velocityY = 0
                yaw = 0
                pitch = 0
                spawnTime = 0
            }
            if teleportCounter != seenTeleports {
                seenTeleports = teleportCounter
                position = SIMD3(0, Self.height(0, 6) + eyeHeight, 6)
                velocityY = 0
            }
            spawnTime += dt
            if spawnTime < 4.3 { return }
            let lookStep = lookDelta - lastLook
            lastLook = lookDelta
            yaw += lookStep.x * 0.004
            pitch = max(-1.2, min(1.2, pitch + lookStep.y * 0.004))

            let forward = SIMD3<Float>(sin(yaw), 0, -cos(yaw))
            let right = SIMD3<Float>(cos(yaw), 0, sin(yaw))
            let speed: Float = speedBoost ? 22.5 : 7.5
            position += (right * move.x + forward * move.y) * speed * dt
            position.x = max(-worldHalf, min(worldHalf, position.x))
            position.z = max(-worldHalf, min(worldHalf, position.z))

            if flyMode {
                if jumpPressed { position.y += 9 * dt }
                let floorY = Self.height(position.x, position.z) + eyeHeight
                if position.y < floorY { position.y = floorY }
                velocityY = 0
                return
            }
            let ground = Self.height(position.x, position.z) + eyeHeight
            let grounded = position.y <= ground + 0.001
            if jumpPressed && grounded && !wasJumping {
                velocityY = 5.6
            }
            wasJumping = jumpPressed
            velocityY -= 14.5 * dt
            position.y += velocityY * dt
            if position.y < ground {
                position.y = ground
                velocityY = 0
            }
        }

        private struct Uniforms {
            var mvp: simd_float4x4
            var lightDir: SIMD4<Float>
            var fog: SIMD4<Float>
        }

        private func drawImmediate(encoder: MTLRenderCommandEncoder, device: MTLDevice, vertices: [Float]) {
            guard let vertexBuffer = device.makeBuffer(bytes: vertices,
                                                       length: vertices.count * MemoryLayout<Float>.size,
                                                       options: .storageModeShared) else { return }
            encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: vertices.count / 9)
        }

        private func drawSeal(encoder: MTLRenderCommandEncoder, device: MTLDevice) {
            let drawProgress = min(spawnTime / 2.8, 1)
            let fade: Float = spawnTime < 4.3 ? 1 : max(0, 1 - (spawnTime - 4.3) / 1.2)
            if fade <= 0 { return }
            let center = SIMD3<Float>(0, 0.03, 6)
            let glow = SIMD3<Float>(0.95 * fade, 0.42 * fade, 0.10 * fade)
            var vertices: [Float] = []
            for (radius, width) in [(Float(2.2), Float(0.09)), (Float(1.75), Float(0.05))] {
                let segments = 72
                let visible = Int(Float(segments) * drawProgress)
                for i in 0..<visible {
                    let mid = (Float(i) + 0.5) / Float(segments) * 2 * .pi
                    let pos = center + SIMD3(cos(mid) * radius, 0, sin(mid) * radius)
                    let segLen = 2 * .pi * radius / Float(segments) + 0.02
                    vertices += Self.boxVertices(center: pos, size: SIMD3(segLen, 0.03, width),
                                                 color: glow, rotationY: -mid)
                }
            }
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
                        let pos = from + (to - from) * (Float(s) / Float(steps))
                        vertices += Self.boxVertices(center: pos, size: SIMD3(0.11, 0.03, 0.11), color: glow)
                    }
                }
            }
            drawImmediate(encoder: encoder, device: device, vertices: vertices)
        }

        private static func boxVertices(center: SIMD3<Float>, size: SIMD3<Float>,
                                        color: SIMD3<Float>, rotationY: Float = 0) -> [Float] {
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
            let c = cos(rotationY), s = sin(rotationY)
            for (normal, corners) in faces {
                let points = corners.map { corner -> SIMD3<Float> in
                    let local = corner * h
                    return center + SIMD3(local.x * c + local.z * s, local.y, -local.x * s + local.z * c)
                }
                for point in [points[0], points[1], points[2], points[0], points[2], points[3]] {
                    out += [point.x, point.y, point.z, normal.x, normal.y, normal.z, color.x, color.y, color.z]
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

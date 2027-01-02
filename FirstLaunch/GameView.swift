#if os(macOS)
import CoreGraphics
#endif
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
    @State private var pressedKeys: Set<Character> = []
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

            #if !os(macOS)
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
            #endif
        }
        .onAppear { runSpawnSequence() }
        #if os(macOS)
        .focusable()
        .onKeyPress { press in
            guard let character = press.characters.first?.lowercased().first else {
                if press.key == .space {
                    jumpPressed = press.phase != .up
                    return .handled
                }
                return .ignored
            }
            if press.phase == .up {
                pressedKeys.remove(character)
            } else {
                pressedKeys.insert(character)
            }
            move.y = (pressedKeys.contains("z") || pressedKeys.contains("w") ? 1 : 0)
                   - (pressedKeys.contains("s") ? 1 : 0)
            move.x = (pressedKeys.contains("d") ? 1 : 0)
                   - (pressedKeys.contains("q") || pressedKeys.contains("a") ? 1 : 0)
            return .handled
        }
        #endif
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
#if os(macOS)
typealias PlatformRepresentable = NSViewRepresentable
#else
typealias PlatformRepresentable = UIViewRepresentable
#endif

struct GameMetalView: PlatformRepresentable {
    @Binding var move: SIMD2<Float>
    @Binding var jumpPressed: Bool
    @Binding var lookDelta: SIMD2<Float>
    var deathCounter: Int
    var teleportCounter: Int
    var flyMode: Bool
    var speedBoost: Bool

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
        view.clearColor = MTLClearColor(red: 0.92, green: 0.72, blue: 0.55, alpha: 1)
        view.colorPixelFormat = .bgra8Unorm
        view.depthStencilPixelFormat = .depth32Float
        view.preferredFramesPerSecond = 60
        context.coordinator.setup(view: view)
        view.delegate = context.coordinator
        return view
    }

    private func updateMetalView(_ view: MTKView, context: Context) {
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
        #if os(macOS)
        private var macKeys: Set<Character> = []
        private var macJump = false
        private var pointerLocked = false
        private var inputMonitors: [Any] = []
        #endif
        private var seenTeleports = 0

        private var queue: MTLCommandQueue?
        private var pipeline: MTLRenderPipelineState?
        private var depthState: MTLDepthStencilState?
        private var chunkBuffers: [String: (buffer: MTLBuffer, count: Int)] = [:]

        private var position = SIMD3<Float>(1187, 7.7, 665)
        private var velocityY: Float = 0
        private var yaw: Float = 0
        private var pitch: Float = 0
        private var lastLook = SIMD2<Float>(0, 0)
        private var wasJumping = false
        private var spawnTime: Float = 0
        private var time: Float = 0
        private let eyeHeight: Float = 1.7
        private let worldHalf: Float = 3000
        private let chunkSize: Float = 64
        #if os(macOS)
        private let chunkRadius = 3
        #else
        private let chunkRadius = 2
        #endif

        func setup(view: MTKView) {
            #if os(macOS)
            installMacInput()
            #endif
            guard let device = view.device else { return }
            queue = device.makeCommandQueue()
            let source = """
            #include <metal_stdlib>
            using namespace metal;
            struct Uniforms { float4x4 mvp; float4 lightDir; float4 fog; float4 camPos; };
            struct VertexIn { float3 position [[attribute(0)]]; float3 normal [[attribute(1)]]; float3 color [[attribute(2)]]; };
            struct VertexOut { float4 position [[position]]; float3 normal; float3 color; float depth; float3 worldPos; };
            vertex VertexOut vertexMain(VertexIn in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
                VertexOut out;
                out.position = u.mvp * float4(in.position, 1.0);
                out.normal = in.normal;
                out.color = in.color;
                out.depth = out.position.w;
                out.worldPos = in.position;
                return out;
            }
            fragment float4 fragmentMain(VertexOut in [[stage_in]], constant Uniforms &u [[buffer(1)]]) {
                float3 n = normalize(in.normal);
                float3 viewDir = normalize(u.camPos.xyz - in.worldPos);
                float3 sunDir = normalize(u.lightDir.xyz);
                // Ciel en dégradé (boîte spéciale marquée en rouge vif)
                if (in.color.r > 1.5) {
                    float k = clamp(normalize(in.worldPos - u.camPos.xyz).y * 1.6 + 0.25, 0.0, 1.0);
                    float3 sky = mix(float3(0.78, 0.86, 0.96), float3(0.30, 0.55, 0.88), k);
                    float sun = pow(max(dot(normalize(in.worldPos - u.camPos.xyz), sunDir), 0.0), 220.0);
                    return float4(sky + sun * float3(1.0, 0.9, 0.7), 1.0);
                }
                float diff = max(dot(n, sunDir), 0.0);
                // Lumière hémisphérique ciel/sol
                float3 ambient = mix(float3(0.32, 0.30, 0.26), float3(0.45, 0.55, 0.70), n.y * 0.5 + 0.5);
                float3 col = in.color * (ambient + diff * float3(1.05, 0.98, 0.88));
                float grain = fract(sin(dot(floor(in.worldPos.xz * 2.0), float2(12.9898, 78.233))) * 43758.5453);
                col *= 0.90 + grain * 0.20;
                // Roughness : éclat spéculaire variable, zones humides brillantes
                float3 halfVec2 = normalize(viewDir + sunDir);
                float rough = 0.35 + grain * 0.6;
                col += pow(max(dot(n, halfVec2), 0.0), mix(90.0, 8.0, rough)) * (1.0 - rough) * 0.35;
                // Translucency : feuillage traversé par le soleil couchant
                if (in.color.g > in.color.r + 0.12 && in.worldPos.y > 2.0) {
                    float back = pow(max(dot(viewDir, -sunDir), 0.0), 3.0);
                    col += back * float3(0.45, 0.55, 0.15);
                }
                // Eau : vagues animées, reflet du ciel en fresnel, éclat du soleil
                if (in.worldPos.y < 0.05 && in.color.b > in.color.r + 0.15) {
                    float t = u.fog.w;
                    float2 p = in.worldPos.xz;
                    float3 wn = normalize(float3(
                        sin(p.x * 0.12 + t * 1.1) * 0.05 + sin((p.x + p.y) * 0.45 - t * 1.8) * 0.025,
                        1.0,
                        cos(p.y * 0.10 - t * 0.9) * 0.05 + cos((p.y - p.x) * 0.38 + t * 1.5) * 0.025));
                    float fresnel = pow(1.0 - max(dot(viewDir, wn), 0.0), 3.0);
                    float3 deep = float3(0.05, 0.22, 0.42);
                    float3 skyRef = float3(0.95, 0.70, 0.50);
                    col = mix(mix(deep, float3(0.55, 0.50, 0.36), 0.35), skyRef, 0.25 + fresnel * 0.65);
                    float3 halfVec = normalize(viewDir + sunDir);
                    float glint = pow(max(dot(wn, halfVec), 0.0), 240.0);
                    col += glint * float3(1.0, 0.95, 0.85) * 1.4;
                }
                float fogK = clamp((in.depth - u.fog.x) / (u.fog.y - u.fog.x), 0.0, 1.0);
                col = mix(col, u.fog.z == 0.0 ? col : float3(0.92, 0.72, 0.55), fogK * 0.85);
                // Grading cinéma : chauds relevés, bleus profonds, contraste doux
                col = col / (col + 0.55) * 1.55;
                col = mix(col, col * float3(1.08, 0.98, 0.88), 0.55);
                float luma = dot(col, float3(0.299, 0.587, 0.114));
                col = mix(float3(luma), col, 1.12);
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
            var h = UInt32(truncatingIfNeeded: x) &* 374761393 &+ UInt32(truncatingIfNeeded: z) &* 668265263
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

        // Relief réel : rectangle maps3d 49,315-52,685 N, -0,68-4,68 E,
        // altitudes libres AWS Terrain Tiles, grille 512x512 embarquée.
        static let heightGrid: [Int16] = {
            guard let url = Bundle.main.url(forResource: "heightmap", withExtension: "bin"),
                  let data = try? Data(contentsOf: url), data.count == 512 * 512 * 2 else { return [] }
            return data.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        }()

        static func height(_ x: Float, _ z: Float) -> Float {
            var h: Float
            if heightGrid.count == 512 * 512 {
                let u = min(max((x + 3000) / 6000, 0), 1) * 511
                let v = min(max((z + 3000) / 6000, 0), 1) * 511
                let i = Int(u), j = Int(v)
                let i2 = min(i + 1, 511), j2 = min(j + 1, 511)
                let fu = u - Float(i), fv = v - Float(j)
                func sample(_ ii: Int, _ jj: Int) -> Float { Float(heightGrid[jj * 512 + ii]) }
                let top = sample(i, j) + (sample(i2, j) - sample(i, j)) * fu
                let bottom = sample(i, j2) + (sample(i2, j2) - sample(i, j2)) * fu
                let real = top + (bottom - top) * fv
                // Mer sous zéro, terres exagérées x0,12 pour lire le relief à 6 km
                h = real < 0 ? real * 0.04 - 1.5 : 1.5 + real * 0.12
                h += noise(x / 16, z / 16) * 0.8
            } else {
                h = noise(x / 420, z / 420) * 90 - 46
            }
            // Plaine d'accueil aplanie autour du spawn (près de Lille) et du sceau
            let distSpawn = sqrt((x - 1187) * (x - 1187) + (z - 665) * (z - 665))
            let flatten = smoothstep(min(max((distSpawn - 26) / 90, 0), 1))
            return 6 + (h - 6) * flatten
        }

        static func smoothstep(_ x: Float) -> Float {
            let c = max(0, min(1, x))
            return c * c * (3 - 2 * c)
        }

        static func terrainColor(height: Float, slope: Float) -> SIMD3<Float> {
            func mix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ k: Float) -> SIMD3<Float> {
                a + (b - a) * min(max(k, 0), 1)
            }
            var color: SIMD3<Float>
            if height < 1.2 {
                color = mix(SIMD3(0.72, 0.63, 0.42), SIMD3(0.82, 0.74, 0.53), height / 1.2)
            } else if height < 16 {
                color = mix(SIMD3(0.25, 0.52, 0.24), SIMD3(0.38, 0.60, 0.28), height / 16)
            } else if height < 34 {
                color = mix(SIMD3(0.38, 0.60, 0.28), SIMD3(0.30, 0.44, 0.30), (height - 16) / 18)
            } else if height < 52 {
                color = mix(SIMD3(0.30, 0.44, 0.30), SIMD3(0.52, 0.50, 0.50), (height - 34) / 18)
            } else {
                color = mix(SIMD3(0.52, 0.50, 0.50), SIMD3(0.94, 0.96, 0.99), (height - 52) / 14)
            }
            if slope > 0.35 {
                color = mix(color, SIMD3(0.47, 0.45, 0.47), min((slope - 0.35) * 2.2, 0.9))
            }
            return color
        }

        private func chunkVertices(cx: Int, cz: Int) -> [Float] {
            var out: [Float] = []
            #if os(macOS)
            let cells = 24
            #else
            let cells = 24
            #endif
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
                var color = Self.terrainColor(height: h, slope: 1 - normal.y)
                let variation = 0.92 + Self.noise(x * 0.08, z * 0.08) * 0.16
                color *= variation
                let occlusion = 0.72 + 0.28 * min(max((h + 4) / 22, 0), 1)
                color *= occlusion * (1 - min(max((1 - normal.y) * 0.55, 0), 0.4))
                // DECAL : chemin de terre qui part du spawn vers le nord
                if abs(x - 1187) < 2.2 && z < 665 && z > 240 && h > 0.8 {
                    color = SIMD3(0.55, 0.44, 0.30) * variation
                }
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
            #if os(macOS)
            let propCount = 70
            #else
            let propCount = 34
            #endif
            for n in 0..<propCount {
                let rx = originX + Self.hash(cx * 131 + n, cz * 17) * chunkSize
                let rz = originZ + Self.hash(cx * 17, cz * 131 + n) * chunkSize
                let h = Self.height(rx, rz)
                if h < 0.6 || h > 34 { continue }
                if sqrt(rx * rx + (rz - 6) * (rz - 6)) < 20 { continue }
                if Self.hash(n, cx + cz) < 0.72 {
                    out += Self.coneVertices(center: SIMD3(rx + 0.7, h + 0.03, rz + 0.5), radius: 2.0, height: 0.06,
                                             color: SIMD3(0.10, 0.22, 0.10))
                    out += Self.coneVertices(center: SIMD3(rx, h, rz), radius: 0.28, height: 2.0,
                                             color: SIMD3(0.36, 0.24, 0.15))
                    out += Self.coneVertices(center: SIMD3(rx, h + 1.5, rz), radius: 1.7, height: 3.6,
                                             color: SIMD3(0.15, 0.40, 0.19))
                    out += Self.coneVertices(center: SIMD3(rx, h + 3.2, rz), radius: 1.15, height: 2.8,
                                             color: SIMD3(0.18, 0.46, 0.21))
                } else {
                    out += Self.coneVertices(center: SIMD3(rx, h, rz), radius: 1.0, height: 1.3,
                                             color: SIMD3(0.48, 0.47, 0.50))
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
                camPosition = SIMD3(1187, 8.5, 669.5)
                camPitch = 1.05
            } else if spawnTime < 4.3 {
                let k = Self.smoothstep((spawnTime - 2.8) / 1.5)
                camPosition = SIMD3(1187, 8.5 + (eyeHeight - 8.5) * k, 669.5 + (665 - 669.5) * k)
                camPitch = 1.05 * (1 - k)
            }
            let camera = Self.rotationX(camPitch) * Self.rotationY(yaw) * Self.translation(-camPosition.x, -camPosition.y, -camPosition.z)
            let base = projection * camera
            var uniforms = Uniforms(mvp: base, lightDir: SIMD4(0.65, 0.38, 0.35, 0), fog: SIMD4(180, 520, 1, time), camPos: SIMD4(position.x, position.y, position.z, 0))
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
                          vertices: Self.boxVertices(center: SIMD3(0, -0.2, 0),
                                                     size: SIMD3(6600, 0.4, 6600),
                                                     color: SIMD3(0.20, 0.48, 0.72)))
            drawSeal(encoder: encoder, device: device)
            drawRain(encoder: encoder, device: device)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()
        }

        #if os(macOS)
        private func installMacInput() {
            guard inputMonitors.isEmpty else { return }
            let keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
                guard let self else { return event }
                if event.keyCode == 53 { // Échap : libérer la souris
                    self.setPointerLock(false)
                    return nil
                }
                if event.keyCode == 49 { // Espace
                    self.macJump = event.type == .keyDown
                    return nil
                }
                guard let character = event.charactersIgnoringModifiers?.lowercased().first else { return event }
                if event.type == .keyDown {
                    self.macKeys.insert(character)
                } else {
                    self.macKeys.remove(character)
                }
                return nil
            }
            let mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .mouseMoved, .leftMouseDragged]) { [weak self] event in
                guard let self else { return event }
                if event.type == .leftMouseDown && !self.pointerLocked {
                    self.setPointerLock(true)
                    return event
                }
                if self.pointerLocked {
                    self.lookDelta += SIMD2(Float(event.deltaX), Float(event.deltaY))
                    if let window = event.window {
                        let center = CGPoint(x: window.frame.midX,
                                             y: NSScreen.main.map { $0.frame.height - window.frame.midY } ?? window.frame.midY)
                        CGWarpMouseCursorPosition(center)
                    }
                }
                return event
            }
            if let keyMonitor { inputMonitors.append(keyMonitor) }
            if let mouseMonitor { inputMonitors.append(mouseMonitor) }
        }

        private func setPointerLock(_ locked: Bool) {
            pointerLocked = locked
            if locked {
                NSCursor.hide()
            } else {
                NSCursor.unhide()
            }
        }
        #endif

        private func stepPhysics() {
            let dt: Float = 1.0 / 60.0
            if deathCounter != seenDeaths {
                seenDeaths = deathCounter
                position = SIMD3(1187, 7.7, 665)
                velocityY = 0
                yaw = 0
                pitch = 0
                spawnTime = 0
            }
            if teleportCounter != seenTeleports {
                seenTeleports = teleportCounter
                position = SIMD3(1187, Self.height(1187, 665) + eyeHeight, 665)
                velocityY = 0
            }
            spawnTime += dt
            time += dt
            if spawnTime < 4.3 { return }
            let lookStep = lookDelta - lastLook
            lastLook = lookDelta
            yaw += lookStep.x * 0.004
            pitch = max(-1.2, min(1.2, pitch + lookStep.y * 0.004))

            let forward = SIMD3<Float>(sin(yaw), 0, -cos(yaw))
            let right = SIMD3<Float>(cos(yaw), 0, sin(yaw))
            let speed: Float = speedBoost ? 22.5 : 7.5
            #if os(macOS)
            let macMove = SIMD2<Float>(
                (macKeys.contains("d") ? 1 : 0) - (macKeys.contains("q") || macKeys.contains("a") ? 1 : 0),
                (macKeys.contains("z") || macKeys.contains("w") ? 1 : 0) - (macKeys.contains("s") ? 1 : 0))
            position += (right * macMove.x + forward * macMove.y) * speed * dt
            #else
            position += (right * move.x + forward * move.y) * speed * dt
            #endif
            position.x = max(-worldHalf, min(worldHalf, position.x))
            position.z = max(-worldHalf, min(worldHalf, position.z))

            if flyMode {
                #if os(macOS)
                if macJump { position.y += 9 * dt }
                #else
                if jumpPressed { position.y += 9 * dt }
                #endif
                let floorY = Self.height(position.x, position.z) + eyeHeight
                if position.y < floorY { position.y = floorY }
                velocityY = 0
                return
            }
            let ground = Self.height(position.x, position.z) + eyeHeight
            let grounded = position.y <= ground + 0.001
            #if os(macOS)
            let jumping = macJump
            #else
            let jumping = jumpPressed
            #endif
            if jumping && grounded && !wasJumping {
                velocityY = 5.6
            }
            wasJumping = jumping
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
            var camPos: SIMD4<Float>
        }

        private func drawImmediate(encoder: MTLRenderCommandEncoder, device: MTLDevice, vertices: [Float]) {
            guard !vertices.isEmpty else { return }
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
            let center = SIMD3<Float>(1187, Self.height(1187, 665) + 0.06, 665)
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
            // Halo d'émission : même sceau, plus large et plus chaud, effet bloom approché
            var halo: [Float] = []
            for i in stride(from: 0, to: vertices.count, by: 9) {
                var v = Array(vertices[i..<(i + 9)])
                v[0] *= 1.06; v[2] = 6 + (v[2] - 6) * 1.06; v[1] += 0.02
                v[6] = 1.0; v[7] = 0.55; v[8] = 0.15
                halo += v
            }
            drawImmediate(encoder: encoder, device: device, vertices: halo)
        }

        // FLUIDS : pluie en particules autour du joueur
        private func drawRain(encoder: MTLRenderCommandEncoder, device: MTLDevice) {
            var vertices: [Float] = []
            let count = 520
            for i in 0..<count {
                let rx = position.x + (Self.hash(i, 7) - 0.5) * 70
                let rz = position.z + (Self.hash(i, 13) - 0.5) * 70
                let fall = (Self.hash(i, 29) * 30 + Float(time) * 17).truncatingRemainder(dividingBy: 30)
                let ry = position.y + 16 - fall
                let ground = Self.height(rx, rz)
                if ry < ground { continue }
                let c = SIMD3<Float>(0.75, 0.85, 1.0)
                let n = SIMD3<Float>(0, 1, 0)
                vertices += [rx, ry, rz, n.x, n.y, n.z, c.x, c.y, c.z]
                vertices += [rx + 0.03, ry, rz, n.x, n.y, n.z, c.x, c.y, c.z]
                vertices += [rx, ry + 0.34, rz, n.x, n.y, n.z, c.x, c.y, c.z]
            }
            drawImmediate(encoder: encoder, device: device, vertices: vertices)
        }

        private static func coneVertices(center: SIMD3<Float>, radius: Float, height: Float,
                                         color: SIMD3<Float>) -> [Float] {
            var out: [Float] = []
            let segments = 10
            let apex = SIMD3<Float>(center.x, center.y + height, center.z)
            for i in 0..<segments {
                let a0 = Float(i) / Float(segments) * 2 * .pi
                let a1 = Float(i + 1) / Float(segments) * 2 * .pi
                let p0 = SIMD3<Float>(center.x + cos(a0) * radius, center.y, center.z + sin(a0) * radius)
                let p1 = SIMD3<Float>(center.x + cos(a1) * radius, center.y, center.z + sin(a1) * radius)
                var normal = simd_cross(p1 - p0, apex - p0)
                normal = simd_normalize(normal)
                for v in [p0, p1, apex] {
                    out += [v.x, v.y, v.z, normal.x, normal.y, normal.z, color.x, color.y, color.z]
                }
            }
            return out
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

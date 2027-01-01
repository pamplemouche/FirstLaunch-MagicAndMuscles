import SwiftUI

struct ContentView: View {
    @State private var screen: AppScreen = .menu
    @State private var hero = HeroProfile()
    @StateObject private var gameCenter = GameCenterManager()

    var body: some View {
        ZStack {
            Color(red: 0.07, green: 0.06, blue: 0.05)
                .ignoresSafeArea()

            switch screen {
            case .menu:
                MenuView(gameCenter: gameCenter) { screen = .configuration }
            case .configuration:
                ConfigurationView(hero: $hero, gameCenter: gameCenter) { screen = .pact }
            case .pact:
                PactView(hero: hero) {
                    Task { await gameCenter.saveAnchor(heroName: hero.name) }
                    screen = .sealed
                }
            case .sealed:
                SealedView(hero: hero) { screen = .menu }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct MenuView: View {
    @ObservedObject var gameCenter: GameCenterManager
    var onStart: () -> Void

    private let parchment = Color(red: 0.91, green: 0.85, blue: 0.70)
    private let ink = Color(red: 0.10, green: 0.08, blue: 0.06)
    private let blood = Color(red: 0.55, green: 0.10, blue: 0.08)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Nº 001")
                    .font(.system(.caption, design: .monospaced).bold())
                Spacer()
                Text("PREMIER LANCEMENT")
                    .font(.system(.caption, design: .monospaced))
            }
            .foregroundStyle(parchment.opacity(0.55))
            .padding(.bottom, 10)

            Rectangle().fill(parchment.opacity(0.35)).frame(height: 1)
            Rectangle().fill(parchment.opacity(0.18)).frame(height: 3).padding(.top, 3)

            Spacer()

            Text("FIRST")
                .font(.system(size: 64, weight: .black, design: .serif))
                .foregroundStyle(parchment)
                .kerning(-1)
            Text("LAUNCH")
                .font(.system(size: 64, weight: .black, design: .serif))
                .foregroundStyle(parchment)
                .kerning(-1)
                .offset(x: 26, y: -14)

            HStack(spacing: 12) {
                Rectangle().fill(blood).frame(width: 44, height: 5)
                Text("MAGIC AND MUSCLES")
                    .font(.system(.subheadline, design: .monospaced).bold())
                    .foregroundStyle(parchment.opacity(0.85))
                    .kerning(2)
            }
            .padding(.top, 6)

            Text("Chaque sort épuise le corps.\nChaque mort te rend ta mémoire.\nPersonne d'autre ne s'en souviendra.")
                .font(.system(.body, design: .serif).italic())
                .foregroundStyle(parchment.opacity(0.65))
                .lineSpacing(4)
                .padding(.top, 26)

            Spacer()

            Button(action: onStart) {
                HStack {
                    Text("COMMENCER")
                        .font(.system(.headline, design: .monospaced).bold())
                        .kerning(3)
                    Spacer()
                    Text("→")
                        .font(.headline.bold())
                }
                .foregroundStyle(ink)
                .padding(.horizontal, 20)
                .padding(.vertical, 18)
                .background(parchment)
            }
            .buttonStyle(.plain)

            HStack {
                Text(gameCenter.statusText.uppercased())
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(parchment.opacity(0.45))
                Spacer()
                Circle()
                    .fill(blood)
                    .frame(width: 26, height: 26)
                    .overlay(Text("FL").font(.system(size: 9, weight: .black, design: .serif)).foregroundStyle(parchment))
                    .rotationEffect(.degrees(-8))
            }
            .padding(.top, 18)
        }
        .padding(28)
    }
}

struct ConfigurationView: View {
    @Binding var hero: HeroProfile
    @ObservedObject var gameCenter: GameCenterManager
    var onDone: () -> Void

    private let accents: [Color] = [.orange, .red, .teal, .purple, .green]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text("Qui es-tu ?")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                Text("Pas de héros imposé. Ce corps est le tien — et la magie le fatiguera comme un vrai corps.")
                    .foregroundStyle(.white.opacity(0.65))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Nom").font(.headline).foregroundStyle(.white)
                    TextField("Ton nom dans ce monde", text: $hero.name)
                        .textFieldStyle(.roundedBorder)
                }

                HeroFigureView(hero: hero)
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)

                sliderRow(title: "Taille", value: $hero.heightCm, range: 150...205,
                          label: "\(Int(hero.heightCm)) cm")
                sliderRow(title: "Musculature", value: $hero.muscle, range: 0...1,
                          label: hero.buildLabel)
                sliderRow(title: "Endurance", value: $hero.endurance, range: 0...1,
                          label: "\(Int(hero.endurance * 100)) %")
                sliderRow(title: "Affinité magique", value: $hero.magicAffinity, range: 0...1,
                          label: "\(Int(hero.magicAffinity * 100)) %")

                VStack(alignment: .leading, spacing: 10) {
                    Text("Couleur").font(.headline).foregroundStyle(.white)
                    HStack(spacing: 14) {
                        ForEach(Array(accents.enumerated()), id: \.offset) { _, color in
                            Circle()
                                .fill(color)
                                .frame(width: 36, height: 36)
                                .overlay(Circle().stroke(.white, lineWidth: hero.accent == color ? 3 : 0))
                                .onTapGesture { hero.accent = color }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Game Center").font(.headline).foregroundStyle(.white)
                    Text("Aucune connexion automatique. Te connecter maintenant, au premier lancement, ancre ta progression. Te connecter plus tard… c'est autre chose.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                    Button {
                        hero.connectGameCenterAtStart = true
                        gameCenter.authenticate()
                    } label: {
                        Text(gameCenter.isAuthenticated ? "Connecté : \(gameCenter.playerName)" : "Se connecter à Game Center")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(gameCenter.isAuthenticated ? Color.green.opacity(0.35) : Color.white.opacity(0.14))
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    Text(gameCenter.statusText)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                }

                Button(action: onDone) {
                    Text("Valider la configuration")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(.orange)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(24)
        }
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, label: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.headline).foregroundStyle(.white)
                Spacer()
                Text(label).foregroundStyle(.orange)
            }
            Slider(value: value, in: range).tint(.orange)
        }
    }
}

struct HeroFigureView: View {
    var hero: HeroProfile

    var body: some View {
        let width = 46 + hero.muscle * 70
        let heightScale = (hero.heightCm - 150) / 55
        VStack(spacing: 0) {
            Circle()
                .fill(hero.accent)
                .frame(width: 44, height: 44)
            RoundedRectangle(cornerRadius: width / 2.4)
                .fill(hero.accent.opacity(0.85))
                .frame(width: width, height: 92 + heightScale * 36)
            HStack(spacing: width * 0.28) {
                Capsule().fill(hero.accent.opacity(0.7))
                    .frame(width: 16 + hero.muscle * 14, height: 62 + heightScale * 24)
                Capsule().fill(hero.accent.opacity(0.7))
                    .frame(width: 16 + hero.muscle * 14, height: 62 + heightScale * 24)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: hero.muscle)
        .animation(.easeInOut(duration: 0.25), value: hero.heightCm)
    }
}

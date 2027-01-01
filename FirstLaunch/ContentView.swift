import SwiftUI

struct ContentView: View {
    @State private var screen: AppScreen = .menu
    @State private var hero = HeroProfile()
    @StateObject private var gameCenter = GameCenterManager()

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.05, green: 0.04, blue: 0.08), Color(red: 0.13, green: 0.07, blue: 0.05)],
                startPoint: .top, endPoint: .bottom
            )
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

    var body: some View {
        VStack(spacing: 28) {
            Spacer()
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.system(size: 64))
                .foregroundStyle(.orange)
            VStack(spacing: 8) {
                Text("FIRST LAUNCH")
                    .font(.system(size: 40, weight: .black, design: .serif))
                    .foregroundStyle(.white)
                Text("Magic and Muscles")
                    .font(.title3.italic())
                    .foregroundStyle(.orange)
                Text("Chaque sort épuise le corps.\nChaque mort te rend ta mémoire.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .padding(.top, 6)
            }
            Spacer()
            Button(action: onStart) {
                Text("Commencer l'aventure")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(.orange)
                    .foregroundStyle(.black)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            Text(gameCenter.statusText)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))
            Text("Prototype du menu d'accueil — v0.1")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.4))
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

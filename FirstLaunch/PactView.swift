import SwiftUI

/// Le pacte final de la configuration.
/// Écrit dans le stéréotype de l'écriture de médecin : illisible.
/// Le joueur signe sans savoir ce qu'il a signé.
struct PactView: View {
    var hero: HeroProfile
    var onSign: () -> Void

    @State private var signaturePoints: [CGPoint] = []
    @State private var hasSigned = false

    private let scribbles: [String] = [
        "Par la présente, le soussigné reconnaît avoir lu, compris et accepté l'ensemble des clauses, annexes et conditions particulières énoncées ci-après, sans réserve ni restriction d'aucune sorte.",
        "Article premier — Le corps du signataire servira de conduit, de réserve et de garantie. Chaque sort lancé épuisera ses muscles comme un effort réel, jusqu'à récupération complète par le repos et la nourriture.",
        "Article deux — En cas de décès du signataire, celui-ci reviendra au point d'ancrage de sa progression. Lui seul conservera la mémoire des vies écoulées. Nul autre ne s'en souviendra.",
        "Article trois — La présente ancre est scellée par la connexion effectuée au premier lancement. Toute connexion ultérieure, tout appareil déclaré en retard, entraînera la mort du signataire et l'effacement de sa progression.",
        "Article quatre — La mémoire du signataire, consignée au tableau de sa demeure, ne devra être lue par aucun tiers. À défaut, le signataire sera relancé dans le rêve sans fin, sans point d'ancrage, jusqu'à ce qu'il en trouve la sortie.",
        "Article cinq — Le signataire reconnaît s'être maudit lui-même, librement, au moment de sa connexion et du premier lancement. Aucune réclamation ne sera recevable. Aucune sortie n'est garantie.",
        "Fait en un seul exemplaire, conservé par le signataire, qui ne pourra jamais le relire."
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Dernière étape")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.white)
                Text("Avant de commencer, un simple document à signer. Une formalité.")
                    .foregroundStyle(.white.opacity(0.65))

                VStack(alignment: .leading, spacing: 14) {
                    Text("PACTE")
                        .font(.title2.bold())
                        .foregroundStyle(.black.opacity(0.75))
                        .frame(maxWidth: .infinity)

                    ForEach(Array(scribbles.enumerated()), id: \.offset) { index, line in
                        Text(line)
                            .font(.custom("SnellRoundhand", size: 17))
                            .foregroundStyle(.black.opacity(0.72))
                            .rotationEffect(.degrees(index % 2 == 0 ? -0.7 : 0.6))
                            .blur(radius: 0.55)
                            .lineSpacing(1)
                    }

                    Divider().background(.black.opacity(0.3))

                    Text("Signature du soussigné\(hero.name.isEmpty ? "" : " : \(hero.name)")")
                        .font(.custom("SnellRoundhand", size: 18))
                        .foregroundStyle(.black.opacity(0.72))
                        .blur(radius: 0.4)

                    SignaturePad(points: $signaturePoints, hasSigned: $hasSigned)
                        .frame(height: 110)
                        .background(.white.opacity(0.55))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(.black.opacity(0.25), lineWidth: 1)
                        )

                    if !signaturePoints.isEmpty {
                        Button("Effacer la signature") {
                            signaturePoints = []
                            hasSigned = false
                        }
                        .font(.caption)
                        .foregroundStyle(.black.opacity(0.6))
                    }
                }
                .padding(22)
                .background(Color(red: 0.96, green: 0.93, blue: 0.84))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .shadow(color: .black.opacity(0.5), radius: 14, y: 6)

                Button(action: onSign) {
                    Text(hasSigned ? "Signer le pacte" : "Signe ci-dessus pour continuer")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(hasSigned ? Color.orange : Color.white.opacity(0.15))
                        .foregroundStyle(hasSigned ? .black : .white.opacity(0.5))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .disabled(!hasSigned)
            }
            .padding(24)
        }
    }
}

struct SignaturePad: View {
    @Binding var points: [CGPoint]
    @Binding var hasSigned: Bool

    var body: some View {
        GeometryReader { _ in
            ZStack {
                if points.isEmpty {
                    Text("Signe ici")
                        .font(.custom("SnellRoundhand", size: 20))
                        .foregroundStyle(.black.opacity(0.35))
                }
                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: first)
                    for point in points.dropFirst() {
                        path.addLine(to: point)
                    }
                }
                .stroke(.black.opacity(0.85), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        points.append(value.location)
                        if points.count > 8 { hasSigned = true }
                    }
            )
        }
    }
}

struct SealedView: View {
    var hero: HeroProfile
    var onRestart: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "seal.fill")
                .font(.system(size: 64))
                .foregroundStyle(.red)
            Text("Pacte scellé.")
                .font(.system(size: 34, weight: .black, design: .serif))
                .foregroundStyle(.white)
            Text(hero.connectGameCenterAtStart
                 ? "Tu t'es connecté dès le début. Ton ancre est posée.\nTu ne sais pas encore ce que tu as signé."
                 : "Tu n'étais pas connecté au début.\nTu ne sais pas encore ce que tu as signé.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.7))
            Spacer()
            Button(action: onRestart) {
                Text("Entrer dans le monde")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(.white.opacity(0.12))
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(28)
    }
}

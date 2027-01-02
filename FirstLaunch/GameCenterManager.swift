import Foundation
import GameKit
#if os(iOS)
import UIKit
#endif

/// Connexion Game Center au premier lancement : c'est elle qui scelle le pacte.
/// L'ancre de progression est une sauvegarde Game Center (GKSavedGame).
@MainActor
final class GameCenterManager: ObservableObject {
    @Published var isAuthenticated = false
    @Published var playerName: String = ""
    @Published var statusText: String = "Game Center : non connecté"
    @Published var anchorDate: Date?

    private let anchorSaveName = "first-launch-anchor"
    private let firstLaunchKey = "firstLaunchConnectedAt"

    func authenticate() {
        let localPlayer = GKLocalPlayer.local
        localPlayer.authenticateHandler = { [weak self] viewController, error in
            Task { @MainActor in
                guard let self else { return }
                if let viewController {
                    #if os(iOS)
                    self.present(viewController)
                    #endif
                    return
                }
                if localPlayer.isAuthenticated {
                    self.isAuthenticated = true
                    self.playerName = localPlayer.displayName
                    self.statusText = "Game Center : connecté (\(localPlayer.displayName))"
                    self.recordFirstLaunchIfNeeded()
                    await self.loadAnchor()
                } else {
                    self.isAuthenticated = false
                    if let error {
                        self.statusText = "Game Center : échec de connexion (\(error.localizedDescription))"
                    } else {
                        self.statusText = "Game Center : non connecté"
                    }
                }
            }
        }
    }

    /// Le premier lancement connecté est le moment où le pacte est scellé.
    private func recordFirstLaunchIfNeeded() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: firstLaunchKey) == nil {
            defaults.set(Date(), forKey: firstLaunchKey)
        }
        anchorDate = defaults.object(forKey: firstLaunchKey) as? Date
    }

    /// Écrit l'ancre de progression dans Game Center.
    func saveAnchor(heroName: String) async {
        guard GKLocalPlayer.local.isAuthenticated else { return }
        let payload: [String: String] = [
            "heroName": heroName,
            "sealedAt": ISO8601DateFormatter().string(from: Date())
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return }
        do {
            _ = try await GKLocalPlayer.local.saveGameData(data, withName: anchorSaveName)
            statusText = "Ancre Game Center posée"
        } catch {
            statusText = "Ancre Game Center : échec (\(error.localizedDescription))"
        }
    }

    private func loadAnchor() async {
        do {
            let saves = try await GKLocalPlayer.local.fetchSavedGames()
            if saves.contains(where: { $0.name == anchorSaveName }) {
                statusText = "Game Center : connecté, ancre retrouvée"
            }
        } catch {
            // Pas d'ancre encore : normal au tout premier lancement.
        }
    }

#if os(iOS)
    private func present(_ viewController: UIViewController) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else { return }
        root.present(viewController, animated: true)
    }
#endif
}

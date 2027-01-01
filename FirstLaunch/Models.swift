import SwiftUI

enum AppScreen {
    case menu
    case configuration
    case pact
    case sealed
    case game
}

struct HeroProfile {
    var name: String = ""
    var heightCm: Double = 175
    var muscle: Double = 0.5
    var endurance: Double = 0.5
    var magicAffinity: Double = 0.5
    var accent: Color = .orange
    var connectGameCenterAtStart: Bool = false

    var buildLabel: String {
        switch muscle {
        case ..<0.33: return "Sec et rapide"
        case ..<0.66: return "Athlétique"
        default: return "Massif"
        }
    }
}

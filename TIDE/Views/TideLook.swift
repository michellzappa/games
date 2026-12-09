import GameShell
import SwiftUI
import UIKit

extension GameLook {
    /// The house look (docs/game-factory.md, bar line 10): pixel buttons
    /// with the shared #1E1822 ink, on a shore palette. Coral, sea and
    /// sand are the three accents; wet sand by day, deep water by night.
    static let tide = GameLook(
        accents: [
            (UIColor(red: 0.88, green: 0.36, blue: 0.30, alpha: 1), UIColor(red: 0.96, green: 0.52, blue: 0.44, alpha: 1)),
            (UIColor(red: 0.13, green: 0.52, blue: 0.58, alpha: 1), UIColor(red: 0.26, green: 0.67, blue: 0.72, alpha: 1)),
            (UIColor(red: 0.85, green: 0.66, blue: 0.30, alpha: 1), UIColor(red: 0.95, green: 0.80, blue: 0.47, alpha: 1)),
        ],
        background: (
            light: UIColor(red: 0.93, green: 0.89, blue: 0.80, alpha: 1),
            dark: UIColor(red: 0.06, green: 0.11, blue: 0.14, alpha: 1)
        ),
        ink: TideInk.ui,
        buttons: .pixel,
        fontDesign: .rounded,
        hasThemes: false
    )
}

/// The house outline colour, the same ink as ALIBI's sprites.
enum TideInk {
    static let ui = UIColor(red: 0.118, green: 0.094, blue: 0.133, alpha: 1)
    static let color = Color(ui)
}

/// Grey-box colours and shapes for the creatures. Colour is the signal;
/// the symbol is the colour-blind backup. Art replaces both in the look
/// stage; the hues stay.
extension Creature {
    var color: Color {
        switch self {
        case .starfish: Color(red: 0.88, green: 0.33, blue: 0.24)
        case .shell: Color(red: 0.95, green: 0.62, blue: 0.75)
        case .crab: Color(red: 0.94, green: 0.55, blue: 0.14)
        case .shrimp: Color(red: 0.96, green: 0.82, blue: 0.25)
        case .urchin: Color(red: 0.48, green: 0.31, blue: 0.63)
        case .bud: Color(red: 0.12, green: 0.64, blue: 0.64)
        case .seaweed: Color(red: 0.43, green: 0.75, blue: 0.27)
        case .pearl: Color(red: 0.93, green: 0.92, blue: 0.88)
        }
    }

    var symbol: String {
        switch self {
        case .starfish: "star.fill"
        case .shell: "fossil.shell.fill"
        case .crab: "triangle.fill"
        case .shrimp: "fish.fill"
        case .urchin: "sun.max.fill"
        case .bud: "camera.macro"
        case .seaweed: "leaf.fill"
        case .pearl: "circle.fill"
        }
    }
}

enum TidePalette {
    static let stone = Color(red: 0.80, green: 0.77, blue: 0.71)
    static let water = Color(red: 0.13, green: 0.52, blue: 0.58)
}

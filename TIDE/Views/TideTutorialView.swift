import GameShell
import SwiftUI

/// The guided first play: match edges, close a square, pick from two,
/// the tide. Every picture is built from the real rule in `TidePool`.
struct TideTutorialView: View {
    let onFinish: () -> Void

    @State private var step = 0

    private static let stepCount = 4

    /// Four tiles whose seams match: starfish, shell, crab and shrimp whole
    /// across the inner seams.
    private static func tiles() -> [TideTile] {
        func t(_ id: Int, _ n: Creature, _ e: Creature, _ s: Creature, _ w: Creature) -> TideTile {
            TideTile(id: id, edges: [n, e, s, w])
        }
        return [
            t(0, .urchin, .starfish, .shell, .seaweed),
            t(1, .pearl, .bud, .crab, .starfish),
            t(2, .shell, .shrimp, .urchin, .pearl),
            t(3, .crab, .seaweed, .bud, .shrimp),
        ]
    }

    private static func pool(count: Int, open: Bool) -> TidePool {
        let spots = [Spot(x: 0, y: 0), Spot(x: 1, y: 0), Spot(x: 0, y: 1), Spot(x: 1, y: 1)]
        var pool = TidePool()
        for (tile, spot) in zip(tiles(), spots).prefix(count) {
            pool.place(tile, at: spot)
        }
        if open, count == 4 { pool.open(.origin, as: .starfish) }
        return pool
    }

    var body: some View {
        TutorialFrame(stepCount: Self.stepCount, step: $step, onFinish: onFinish) {
            VStack(alignment: .leading, spacing: 18) {
                switch step {
                case 0:
                    TutorialText.heading("Match the creatures", "Each edge holds half a creature. A tile fits where every touching edge shows the same one.")
                    picture(Self.pool(count: 2, open: false))
                    TutorialText.paragraph("Tiles never turn. Spots where the tile fits glow; tap one to place it.")
                case 1:
                    TutorialText.heading("Close a square", "Four tiles in a 2 by 2 square open an anemone in the gap between them.")
                    picture(Self.pool(count: 4, open: true))
                    TutorialText.paragraph("The anemone takes the colour of one creature on the square's inner seams. When more than one is free, you choose. Each colour opens once.")
                case 2:
                    TutorialText.heading("Pick one of two", "You see two tiles. Place one; the other goes to the bottom of the stack.")
                    TutorialText.ruleRow("hand.tap", "Plan the gaps", "A square needs a tile that matches two edges. Leave holes the stack can fill.")
                    TutorialText.ruleRow("drop", "Washed away", "If neither tile fits anywhere, tap one to wash it away.")
                    TutorialText.ruleRow("arrow.uturn.backward", "Undo", "Take back your last move.")
                default:
                    TutorialText.heading("Before the tide goes out", "Open an anemone of every colour before the tiles run out.")
                    TutorialText.ruleRow("water.waves", "The tide line", "The water at the bottom is the tiles left.")
                    TutorialText.ruleRow("star.fill", "Score", "Anemones plus the tiles you did not need.")
                    TutorialText.ruleRow("calendar", "Daily Shore", "One pool a day, the same for everyone.")
                }
            }
        }
    }

    private func picture(_ pool: TidePool) -> some View {
        TidePoolView(pool: pool)
            .frame(height: 240)
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
    }
}

/// The idea behind TIDE.
struct TIDEIdeaView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TutorialText.heading("One rule, one shore", "Edge matching is one of the oldest tile puzzles. TIDE adds a goal that works against it.")
                    TutorialText.paragraph("A tile that touches one neighbour is easy to place. A tile that closes a square has to match two, and only squares open anemones, so each placement leaves gaps you will need to fill later.")
                    TutorialText.paragraph("Seeing two tiles at once lets you plan for those gaps instead of hoping for them.")
                    TutorialText.paragraph("Harder shores use more colours and fewer tiles. The rule stays the same.")
                }
                .padding(24)
            }
            .background(Appearance.shared.gameBackground)
            .navigationTitle("The idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

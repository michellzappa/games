import GameShell
import GridKit
import Observation
import SwiftUI

/// A scripted pool for one tutorial step: a few tiles on the shore, a hand
/// in a fixed order, and the spot the step wants. The rules are
/// `TidePool`'s; only the order of tiles is scripted.
@MainActor
@Observable
final class TideLesson {
    private(set) var pool: TidePool
    private(set) var hand: [TideTile]
    private(set) var pending: Spot?
    private(set) var missed = false
    private(set) var bloomToken = 0
    private(set) var lastBloom: TidePool.Gap?
    private let start: (TidePool, [TideTile])
    /// When set, a placement elsewhere counts as a miss to explain.
    let target: Spot?

    init(pool: TidePool, hand: [TideTile], target: Spot? = nil) {
        self.pool = pool
        self.hand = hand
        self.target = target
        start = (pool, hand)
    }

    var legal: [Spot] {
        guard pending == nil, !missed, let tile = hand.first else { return [] }
        return pool.spots(for: tile)
    }

    var closing: Set<Spot> { Set(legal.filter { !pool.wouldClose(at: $0).isEmpty }) }
    var placed: Bool { hand.count < start.1.count }
    var bloomed: Bool { pool.anemoneCount > start.0.anemoneCount }

    func place(_ spot: Spot) {
        guard let tile = hand.first, pending == nil, pool.fits(tile, at: spot) else { return }
        hand.removeFirst()
        if let target, spot != target { missed = true }
        for square in pool.place(tile, at: spot) {
            let free = pool.freeColours(of: square)
            if free.count > 1 { pending = square } else if let only = free.first { open(square, only) } else { pool.shut(square) }
        }
    }

    func choose(_ creature: Creature) {
        guard let square = pending else { return }
        pending = nil
        open(square, creature)
    }

    func reset() {
        pool = start.0
        hand = start.1
        pending = nil
        missed = false
    }

    private func open(_ square: Spot, _ creature: Creature) {
        pool.open(square, as: creature)
        lastBloom = TidePool.Gap(square: square, creature: creature)
        bloomToken += 1
        GameAudio.shared.play(.chime(step: pool.anemoneCount))
    }
}

/// The guided first play. It shows the goal first, then every part of the
/// rule on a real pool the learner touches, then the choices a turn
/// offers and why one beats another, then a small practice pool with the
/// coach on hand.
struct TideTutorialView: View {
    let onFinish: () -> Void

    @State private var step = 0
    @State private var match = TideTutorialView.matchLesson()
    @State private var square = TideTutorialView.squareLesson()
    @State private var practice = TideTutorialView.freshPractice()

    private static let stepCount = 9
    private static let practiceStep = 8

    // MARK: Scripted tiles

    /// Four tiles whose inner seams make a starfish, a shell, a crab and a
    /// shrimp.
    private static let a = TideTile(id: 100, edges: [.urchin, .starfish, .shell, .seaweed])
    private static let b = TideTile(id: 101, edges: [.pearl, .bud, .crab, .starfish])
    private static let c = TideTile(id: 102, edges: [.shell, .shrimp, .urchin, .pearl])
    private static let d = TideTile(id: 103, edges: [.crab, .seaweed, .bud, .shrimp])
    private static let corner = Spot(x: 1, y: 1)

    private static func pool(_ tiles: [(TideTile, Spot)]) -> TidePool {
        var pool = TidePool()
        for (tile, spot) in tiles { pool.place(tile, at: spot) }
        return pool
    }

    private static var lShape: TidePool {
        pool([(a, .origin), (b, Spot(x: 1, y: 0)), (c, Spot(x: 0, y: 1))])
    }

    private static func matchLesson() -> TideLesson {
        TideLesson(pool: pool([(a, .origin)]), hand: [b])
    }

    private static func squareLesson() -> TideLesson {
        TideLesson(pool: lShape, hand: [d], target: corner)
    }

    /// A small pool the coach wins, so the practice is fair.
    private static func freshPractice(after seed: UInt64 = 0) -> TideGame {
        var s = seed
        while true {
            s += 1
            let trial = TideGame(level: .practice(seed: s))
            TideCoach.play(trial)
            if trial.status == .won { return TideGame(level: .practice(seed: s)) }
        }
    }

    /// A finished practice pool, played by the coach, for the goal step.
    private static let finished: TidePool = {
        var s: UInt64 = 40
        while true {
            s += 1
            let game = TideGame(level: .practice(seed: s))
            TideCoach.play(game)
            if game.status == .won { return game.pool }
        }
    }()

    // MARK: Steps

    var body: some View {
        TutorialFrame(
            stepCount: Self.stepCount,
            step: $step,
            canAdvance: canAdvance,
            blockedHint: blockedHint,
            onFinish: onFinish
        ) {
            VStack(alignment: .leading, spacing: 16) {
                switch step {
                case 0: goalStep
                case 1: tileStep
                case 2: matchStep
                case 3: squareStep
                case 4: colourStep
                case 5: choicesStep
                case 6: cornerStep
                case 7: tideStep
                default: practiceStep
                }
            }
        } extra: {
            extra
        }
    }

    private var canAdvance: Bool {
        switch step {
        case 2: match.placed
        case 3: square.bloomed
        case Self.practiceStep: practice.status == .won
        default: true
        }
    }

    private var blockedHint: String? {
        switch step {
        case 2: "Tap the glowing spot."
        case 3: square.missed ? "Tap Reset and try the corner." : "Close the square, then pick a colour."
        case Self.practiceStep: "Open all four anemones, or tap Skip."
        default: nil
        }
    }

    @ViewBuilder
    private var extra: some View {
        if step == 3 && square.missed {
            Button("Reset") { square.reset() }
                .buttonStyle(.game(.secondary, tint: .third, size: .large))
        } else if step == Self.practiceStep {
            if practice.status == .ebbed {
                Button("New pool") { practice = Self.freshPractice(after: practice.level.seed) }
                    .buttonStyle(.game(.secondary, tint: .third, size: .large))
            } else {
                Button {
                    practice.hint()
                } label: {
                    Label("Hint", systemImage: "lightbulb")
                }
                .buttonStyle(.game(.secondary, tint: .third, size: .large))
                .disabled(practice.isOver)
            }
        }
    }

    private var goalStep: some View {
        Group {
            TutorialText.heading("Fill every bud", "Each pool has a row of buds at the top, one per colour. You win when every bud is filled.")
            HStack(spacing: 8) {
                ForEach(Creature.allCases.prefix(4)) { TideBud(creature: $0, open: true, size: 30) }
            }
            .frame(maxWidth: .infinity)
            picture(Self.finished, height: 250)
            TutorialText.paragraph("A bud fills when an anemone of its colour opens. Anemones open in the gaps between tiles, like the four in this finished pool. You lay tiles from a small stack, and the pool ends when the stack runs out.")
        }
    }

    private var tileStep: some View {
        Group {
            TutorialText.heading("A tile is four half creatures", "Each edge of a stone holds half a creature. The colour tells you which.")
            TideTileView(tile: Self.a, side: 150)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            TutorialText.ruleRow("arrow.up", "Top: half an urchin", "It needs another half urchin above it.")
            TutorialText.ruleRow("arrow.right", "Right: half a starfish", "Its partner sits on the left edge of the next tile.")
            TutorialText.ruleRow("lock.rotation", "Tiles never turn", "Where the creatures sit is the puzzle.")
        }
    }

    private var matchStep: some View {
        Group {
            TutorialText.heading("Match every touching edge", "A tile fits next to the pool when every edge it touches shows the same creature.")
            lessonBoard(match, height: 220)
            HStack {
                Spacer()
                ForEach(match.hand) { TideTileView(tile: $0, side: 70) }
                Spacer()
            }
            TutorialText.paragraph(match.placed
                ? "The starfish is whole across the seam. That is a match."
                : "This tile has half a starfish on its left. Only one spot glows: the right of the pool, next to the other half. Tap it.")
        }
    }

    private var squareStep: some View {
        Group {
            TutorialText.heading("Close a square", "Four tiles in a 2 by 2 square open an anemone in the gap between them.")
            lessonBoard(square, height: 230, choosing: square.pending)
            if square.pending != nil {
                lessonChooser
            } else {
                HStack {
                    Spacer()
                    ForEach(square.hand) { TideTileView(tile: $0, side: 70) }
                    Spacer()
                }
            }
            TutorialText.paragraph(squareText)
        }
    }

    private var squareText: String {
        if square.missed { return "That fits, but it closes nothing: no anemone. A legal spot is not always a good one." }
        if square.bloomed { return "The anemone opened and its bud is filled. One square, one anemone." }
        if square.pending != nil { return "The square is closed. Its four inner seams hold a starfish, a shell, a crab and a shrimp. The anemone takes the colour of one of them: pick one." }
        return "Two spots glow. The one with a bud closes the square: it matches the crab above and the shrimp on its left."
    }

    private var lessonChooser: some View {
        HStack(spacing: 10) {
            Spacer()
            ForEach(square.pending.map { square.pool.freeColours(of: $0) } ?? []) { creature in
                Button { square.choose(creature) } label: {
                    VStack(spacing: 4) {
                        TideBud(creature: creature, open: true, size: 46)
                        Text(creature.name).font(.caption2)
                    }
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    private var colourStep: some View {
        Group {
            TutorialText.heading("Each colour opens once", "Once a colour has an anemone, no other square can open it.")
            picture(square.bloomed ? square.pool : Self.lShape, height: 200)
            TutorialText.ruleRow("camera.macro", "Pick the scarce colour", "When a square offers several colours, take the one you are least likely to get again. The others will turn up in later squares.")
            TutorialText.ruleRow("circle.slash", "A shut bud", "A square whose four seam colours are all open already stays shut. It wastes four tiles, so watch the seams before you close one.")
        }
    }

    private var choicesStep: some View {
        Group {
            TutorialText.heading("Your three choices", "Every turn you see two tiles. That is where the game is.")
            TutorialText.ruleRow("square.on.square", "Which tile", "Place one. The other goes to the bottom of the stack and comes back later.")
            TutorialText.ruleRow("hand.tap", "Where", "Spots that glow fit. A spot with a bud also closes a square.")
            TutorialText.ruleRow("camera.macro", "Which colour", "When a square offers more than one free colour, you pick.")
            TutorialText.paragraph("Close a square when it opens a colour you still need. When nothing closes, place the tile so it builds a corner for later.")
        }
    }

    private var cornerStep: some View {
        let hole = Self.corner
        let demands = Self.lShape.demands(at: hole)
        let sample = TideLevel(kind: .random, shore: .dawn, seed: 11).stack()
        let fitting = sample.filter { Self.lShape.fits($0, at: hole) }.count
        let words = demands.map { "a \($0.creature.name.lowercased()) on its \(sideName($0.side))" }.joined(separator: " and ")
        return Group {
            TutorialText.heading("Build corners", "A corner is an empty cell with three tiles of a square around it.")
            TidePoolView(pool: Self.lShape, legal: [hole], suggested: hole)
                .frame(height: 220)
                .frame(maxWidth: .infinity)
                .allowsHitTesting(false)
            TutorialText.paragraph("This corner needs \(words). In a fresh Dawn Pools stack, \(fitting) of \(sample.count) tiles match both.")
            TutorialText.ruleRow("checkmark.circle", "A good corner", "Many tiles can fill it, and its seams hold colours you still need.")
            TutorialText.ruleRow("xmark.circle", "A dead corner", "It needs a pair no tile has. It stays a hole and its square never opens.")
            TutorialText.ruleRow("lightbulb", "Hint", "In a game, the bulb shows a good move and says why.")
        }
    }

    private var tideStep: some View {
        Group {
            TutorialText.heading("Before the tide goes out", "The water at the bottom of the screen is the stack. It shrinks with every tile.")
            TutorialText.ruleRow("drop", "Washed away", "When neither tile fits anywhere, tap one to wash it away. That tile is gone.")
            TutorialText.ruleRow("arrow.uturn.backward", "Undo", "Take back your last move.")
            TutorialText.ruleRow("star", "Score", "Anemones plus the tiles you did not need. Finish early to score more.")
            TutorialText.ruleRow("calendar", "Daily Shore", "One pool a day, the same for everyone.")
        }
    }

    private var practiceStep: some View {
        Group {
            TutorialText.heading("Practice pool", "Four colours, a short stack. Use Hint whenever you are unsure.")
            TideBuds(game: practice)
                .frame(maxWidth: .infinity)
            TideBoard(game: practice)
                .frame(height: 300)
            TideTurnPanel(game: practice, tileSide: 64)
            if practice.status == .won {
                TutorialText.paragraph("Every bud is filled. On the real shores there are more colours and the stack is tighter.")
            } else if practice.status == .ebbed {
                TutorialText.paragraph("The tide went out. Tap New pool and try again.")
            }
        }
        .haptic(practice.pulse)
        .onChange(of: practice.placeToken) { _, _ in GameAudio.shared.play(.deal) }
        .onChange(of: practice.bloomToken) { _, _ in GameAudio.shared.play(.chime(step: practice.anemones)) }
    }

    // MARK: Pictures

    private func sideName(_ side: Side) -> String {
        switch side {
        case .north: "top"
        case .east: "right"
        case .south: "bottom"
        case .west: "left"
        }
    }

    private func picture(_ pool: TidePool, height: CGFloat) -> some View {
        TidePoolView(pool: pool)
            .padding(6)
            .background(TideGround().clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)))
            .frame(height: height)
            .frame(maxWidth: .infinity)
            .allowsHitTesting(false)
    }

    private func lessonBoard(_ lesson: TideLesson, height: CGFloat, choosing: Spot? = nil) -> some View {
        TidePoolView(
            pool: lesson.pool,
            legal: lesson.legal,
            closing: lesson.closing,
            choosing: choosing,
            bloom: lesson.lastBloom,
            bloomToken: lesson.bloomToken,
            onPlace: { lesson.place($0) }
        )
        .padding(6)
        .background(TideGround().clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous)))
        .frame(height: height)
        .frame(maxWidth: .infinity)
    }
}

/// The idea behind TIDE: why the rule is a game and what a good move is.
struct TIDEIdeaView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TutorialText.heading("One rule, one shore", "Edge matching is one of the oldest tile puzzles. TIDE adds a goal that works against it.")
                    TutorialText.paragraph("A tile that touches one neighbour is easy to place: it matches one edge. A tile that closes a square has to match two, and only squares open anemones. So the easy placements do not score, and the ones that score are hard.")
                    TutorialText.paragraph("That makes every turn a trade. Place for now, and close a square if one is open. Or place for later, and leave a corner that the stack can fill. A corner that needs a common pair will close soon; a corner that needs a rare pair can sit empty all game.")
                    TutorialText.paragraph("Seeing two tiles at once is what lets you plan. With one tile, luck decides most pools. With two, you can keep the tile that fits your corner and send the other back.")
                    TutorialText.paragraph("The colour choice is the last lever. A colour with few edges left in the stack is hard to find again, so take it when a square offers it.")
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

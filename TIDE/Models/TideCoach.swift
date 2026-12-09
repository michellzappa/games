import Foundation

/// One suggested move and the reason for it, in the player's words.
struct TideAdvice: Equatable {
    enum Move: Equatable {
        case place(tile: Int, spot: Spot)
        case wash(tile: Int)
        case choose(Creature)
    }

    let move: Move
    let reason: String
}

/// The strategy the hint, the tutorial and the tuning test share. It looks
/// one move ahead and values a pool by its anemones plus its corners: an
/// empty cell with three filled neighbours of a square, worth more when
/// many tiles left in the stack fit it and when it would open a colour
/// still closed. The same bot set the shore ladder (docs/tide.md §5).
enum TideCoach {
    /// A corner: an empty cell that would close at least one square.
    struct Corner: Equatable {
        let spot: Spot
        /// Squares it closes, and how many of them have a free colour.
        let squares: Int
        let fresh: Int
        /// Tiles in the stack that fit it.
        let fitting: Int
    }

    static func corners(_ pool: TidePool, stack: [TideTile]) -> [Corner] {
        let used = pool.opened
        return pool.frontier.compactMap { spot in
            let squares = pool.wouldClose(at: spot)
            guard !squares.isEmpty else { return nil }
            let fresh = squares.filter { square in
                seamsAround(pool, square: square, missing: spot).contains { !used.contains($0) }
            }.count
            let fitting = stack.filter { pool.fits($0, at: spot) }.count
            return Corner(spot: spot, squares: squares.count, fresh: fresh, fitting: fitting)
        }
    }

    /// The seam creatures already fixed around a square whose cell
    /// `missing` is still empty: the two seams that do not touch it.
    private static func seamsAround(_ pool: TidePool, square: Spot, missing: Spot) -> [Creature] {
        let a = pool.tile(at: square), b = pool.tile(at: Spot(x: square.x + 1, y: square.y))
        let c = pool.tile(at: Spot(x: square.x, y: square.y + 1)), d = pool.tile(at: Spot(x: square.x + 1, y: square.y + 1))
        var seams: [Creature] = []
        if let a, b != nil { seams.append(a.edge(.east)) }
        if let a, c != nil { seams.append(a.edge(.south)) }
        if let b, d != nil { seams.append(b.edge(.south)) }
        if let c, d != nil { seams.append(c.edge(.east)) }
        return seams
    }

    static func value(_ pool: TidePool, stack: [TideTile]) -> Double {
        var value = Double(pool.anemoneCount) * 10
        for corner in corners(pool, stack: stack) {
            let share = stack.isEmpty ? 0 : min(1, Double(corner.fitting * 3) / Double(stack.count))
            value += Double(corner.fresh) * share * 6 - (corner.fitting == 0 ? 1.5 * Double(corner.squares) : 0)
        }
        return value
    }

    /// The colour with the fewest edges left in the stack: the hardest to
    /// get later, so the one to take now.
    static func rarest(_ colours: [Creature], in stack: [TideTile]) -> Creature {
        var supply = [Creature: Int]()
        for t in stack { for c in t.edges { supply[c, default: 0] += 1 } }
        return colours.min { (supply[$0] ?? 0, $0.rawValue) < (supply[$1] ?? 0, $1.rawValue) }!
    }

    private static func supply(_ creature: Creature, in stack: [TideTile]) -> Int {
        stack.reduce(0) { $0 + $1.edges.filter { $0 == creature }.count }
    }

    /// The best placement for this hand, or nil when nothing fits.
    static func bestPlacement(pool: TidePool, hand: [TideTile], stack: [TideTile]) -> (tile: Int, spot: Spot, after: TidePool, rest: [TideTile])? {
        var best: (value: Double, tile: Int, spot: Spot, after: TidePool, rest: [TideTile])?
        for (i, tile) in hand.enumerated() {
            let rest = stack + hand.enumerated().filter { $0.offset != i }.map(\.element)
            for spot in pool.spots(for: tile) {
                var after = pool
                for square in after.place(tile, at: spot) {
                    let free = after.freeColours(of: square)
                    if free.isEmpty { after.shut(square) } else { after.open(square, as: rarest(free, in: rest)) }
                }
                let v = value(after, stack: rest)
                if best == nil || v > best!.value { best = (v, i, spot, after, rest) }
            }
        }
        return best.map { ($0.tile, $0.spot, $0.after, $0.rest) }
    }

    static func advice(for game: TideGame) -> TideAdvice? {
        let stack = game.turn.stack
        switch game.status {
        case .choosing:
            guard let choice = game.choice else { return nil }
            let pick = rarest(choice.colours, in: stack)
            let left = supply(pick, in: stack)
            return TideAdvice(move: .choose(pick), reason: "Open the \(pick.name.lowercased()). Only \(left) \(pick.name.lowercased()) \(left == 1 ? "edge is" : "edges are") left in the stack, so it is the hardest colour to get later.")
        case .playing where game.mustWash:
            // Keep the tile whose creatures are scarce; wash the common one.
            let scores = game.hand.map { tile in tile.edges.reduce(0) { $0 + supply($1, in: stack) } }
            let wash = scores.indices.max { scores[$0] < scores[$1] } ?? 0
            return TideAdvice(move: .wash(tile: wash), reason: "Neither tile fits. Wash this one: its creatures are common in the stack, so you lose the least.")
        case .playing:
            guard let best = bestPlacement(pool: game.pool, hand: game.hand, stack: stack) else { return nil }
            let opened = best.after.anemoneCount - game.pool.anemoneCount
            if opened > 0 {
                let new = best.after.opened.subtracting(game.pool.opened).map(\.name).sorted().joined(separator: " and ")
                return TideAdvice(move: .place(tile: best.tile, spot: best.spot), reason: "This closes a square and opens the \(new.lowercased()) anemone.")
            }
            let before = Set(corners(game.pool, stack: best.rest).map(\.spot))
            let made = corners(best.after, stack: best.rest).filter { !before.contains($0.spot) && $0.fresh > 0 && $0.fitting > 0 }
            if let corner = made.max(by: { $0.fitting < $1.fitting }) {
                return TideAdvice(move: .place(tile: best.tile, spot: best.spot), reason: "Nothing closes a square yet. This makes a corner that \(corner.fitting) of the \(best.rest.count) tiles left can fill.")
            }
            return TideAdvice(move: .place(tile: best.tile, spot: best.spot), reason: "Nothing closes a square yet. This keeps the pool tight, so later tiles meet two edges.")
        default:
            return nil
        }
    }

    /// Plays a whole pool with the coach's moves. The tuning test and the
    /// tutorial's sample pool use it.
    static func play(_ game: TideGame) {
        while !game.isOver {
            switch game.status {
            case .choosing:
                game.choose(rarest(game.choice!.colours, in: game.turn.stack))
            case .playing where game.mustWash:
                game.wash(0)
            case .playing:
                guard let best = bestPlacement(pool: game.pool, hand: game.hand, stack: game.turn.stack) else { return }
                game.select(best.tile)
                game.place(at: best.spot)
            default:
                return
            }
        }
    }
}

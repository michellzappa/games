import GridKit
import XCTest
@testable import TIDE

/// The rule, the turn and the shore tuning. Every stack is seeded, so a
/// failure reproduces exactly.
final class TideTests: XCTestCase {
    private func tile(_ id: Int, _ n: Creature, _ e: Creature, _ s: Creature, _ w: Creature) -> TideTile {
        TideTile(id: id, edges: [n, e, s, w])
    }

    // MARK: Rule

    func testFirstTileFitsOnlyTheOrigin() {
        let pool = TidePool()
        let t = tile(0, .crab, .crab, .crab, .crab)
        XCTAssertTrue(pool.fits(t, at: .origin))
        XCTAssertFalse(pool.fits(t, at: Spot(x: 1, y: 0)))
    }

    func testEveryTouchingEdgeMustMatch() {
        var pool = TidePool()
        pool.place(tile(0, .urchin, .starfish, .shell, .seaweed), at: .origin)
        XCTAssertTrue(pool.fits(tile(1, .pearl, .bud, .crab, .starfish), at: Spot(x: 1, y: 0)))
        XCTAssertFalse(pool.fits(tile(2, .pearl, .bud, .crab, .shell), at: Spot(x: 1, y: 0)))
        // Not touching the pool.
        XCTAssertFalse(pool.fits(tile(3, .starfish, .starfish, .starfish, .starfish), at: Spot(x: 2, y: 0)))
        // Occupied.
        XCTAssertFalse(pool.fits(tile(4, .urchin, .starfish, .shell, .seaweed), at: .origin))
    }

    private func closedSquare() -> (TidePool, [Spot]) {
        var pool = TidePool()
        pool.place(tile(0, .urchin, .starfish, .shell, .seaweed), at: .origin)
        pool.place(tile(1, .pearl, .bud, .crab, .starfish), at: Spot(x: 1, y: 0))
        pool.place(tile(2, .shell, .shrimp, .urchin, .pearl), at: Spot(x: 0, y: 1))
        let closed = pool.place(tile(3, .crab, .seaweed, .bud, .shrimp), at: Spot(x: 1, y: 1))
        return (pool, closed)
    }

    func testFourTilesCloseASquareWithItsSeamColours() {
        let (pool, closed) = closedSquare()
        XCTAssertEqual(closed, [.origin])
        XCTAssertEqual(pool.seams(of: .origin).map(Set.init), [.starfish, .shell, .crab, .shrimp])
        XCTAssertEqual(pool.freeColours(of: .origin), [.starfish, .shell, .crab, .shrimp])
    }

    func testAColourOpensOnlyOnce() {
        var (pool, _) = closedSquare()
        pool.open(.origin, as: .crab)
        XCTAssertEqual(pool.opened, [.crab])
        XCTAssertFalse(pool.freeColours(of: .origin).contains(.crab))
        XCTAssertEqual(pool.anemoneCount, 1)
    }

    func testTheStackIsBalancedPerSide() {
        var generator = SeededGenerator(seed: 7)
        let stack = TideTile.stack(count: 36, colours: 8, using: &generator)
        XCTAssertEqual(stack.count, 36)
        for side in Side.allCases {
            var counts = [Creature: Int]()
            for t in stack { counts[t.edge(side), default: 0] += 1 }
            XCTAssertEqual(counts.count, 8)
            XCTAssertLessThanOrEqual(counts.values.max()! - counts.values.min()!, 1)
        }
    }

    func testALevelIsASeed() {
        let a = TideLevel(kind: .random, shore: .coral, seed: 42).stack()
        let b = TideLevel(kind: .random, shore: .coral, seed: 42).stack()
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, TideLevel(kind: .random, shore: .coral, seed: 43).stack())
    }

    // MARK: Turn

    func testTheGameStartsWithOneTileAndAHandOfTwo() {
        let game = TideGame(level: TideLevel(kind: .random, shore: .coral, seed: 1))
        XCTAssertEqual(game.pool.cells.count, 1)
        XCTAssertEqual(game.hand.count, 2)
        XCTAssertEqual(game.tilesLeft, 35)
        XCTAssertEqual(game.status, .playing)
    }

    func testPlacingSendsTheOtherTileToTheBottomAndUndoRestores() throws {
        // The first seed whose opening hand has a legal move; some hands
        // open with nothing that fits.
        let game = try XCTUnwrap((1...50).lazy
            .map { TideGame(level: TideLevel(kind: .random, shore: .coral, seed: UInt64($0))) }
            .first { !$0.legalSpots.isEmpty })
        let spot = try XCTUnwrap(game.legalSpots.first)
        let other = game.hand[1 - game.selected]
        let before = game.turn
        XCTAssertTrue(game.place(at: spot))
        XCTAssertEqual(game.pool.cells.count, 2)
        XCTAssertEqual(game.turn.stack.last, other)
        XCTAssertEqual(game.tilesLeft, 34)
        game.undo()
        XCTAssertEqual(game.turn, before)
        XCTAssertFalse(game.canUndo)
    }

    func testAnIllegalSpotIsRefused() {
        let game = TideGame(level: TideLevel(kind: .random, shore: .coral, seed: 3))
        XCTAssertFalse(game.place(at: Spot(x: 5, y: 5)))
        XCTAssertEqual(game.pool.cells.count, 1)
    }

    // MARK: Tuning

    /// The Swift port of the rule probe's smart bot reproduces the shore
    /// ladder: Coral Cove (the daily) stays in the fair band and Dawn
    /// Pools is gentle. Wide bounds: 80 pools, about four standard errors.
    func testShoreWinRatesMatchTheProbe() {
        let coral = TideBot.winRate(.coral, pools: 80)
        XCTAssertGreaterThan(coral, 0.35, "Coral Cove too hard: \(coral)")
        XCTAssertLessThan(coral, 0.80, "Coral Cove too easy: \(coral)")
        let dawn = TideBot.winRate(.dawn, pools: 40)
        XCTAssertGreaterThan(dawn, 0.75, "Dawn Pools too hard: \(dawn)")
    }

    func testAdviceIsALegalMove() {
        for seed in 1...20 {
            let game = TideGame(level: TideLevel(kind: .random, shore: .coral, seed: UInt64(seed)))
            for _ in 0..<12 where !game.isOver {
                let advice = try! XCTUnwrap(TideCoach.advice(for: game))
                switch advice.move {
                case .place(let tile, let spot):
                    XCTAssertTrue(game.pool.fits(game.hand[tile], at: spot))
                    game.select(tile)
                    XCTAssertTrue(game.place(at: spot))
                case .wash(let tile):
                    XCTAssertTrue(game.mustWash)
                    game.wash(tile)
                case .choose(let creature):
                    XCTAssertTrue(game.choice!.colours.contains(creature))
                    game.choose(creature)
                }
                XCTAssertFalse(advice.reason.isEmpty)
            }
        }
    }

    func testAHintKeepsThePoolOffTheLeaderboard() {
        let game = TideGame(level: TideLevel(kind: .random, shore: .dawn, seed: 5))
        game.hint()
        XCTAssertTrue(game.hintUsed)
        XCTAssertNotNil(game.advice)
        TideCoach.play(game)
        XCTAssertNil(TIDELeaderboard.score(for: game))
    }

    func testPracticeIsASmallPool() {
        let level = TideLevel.practice(seed: 1)
        XCTAssertEqual(level.colours, 4)
        XCTAssertEqual(level.stack().count, level.tiles)
    }

    func testRandomPlayAlmostNeverWins() {
        var wins = 0
        for seed in 1...60 {
            let game = TideGame(level: TideLevel(kind: .random, shore: .coral, seed: UInt64(seed)))
            var generator = SeededGenerator(seed: UInt64(seed))
            while !game.isOver {
                switch game.status {
                case .choosing:
                    game.choose(game.choice!.colours.randomElement(using: &generator)!)
                case .playing where game.mustWash:
                    game.wash(0)
                case .playing:
                    let moves = game.hand.indices.flatMap { i in game.pool.spots(for: game.hand[i]).map { (i, $0) } }
                    let (i, spot) = moves.randomElement(using: &generator)!
                    game.select(i)
                    game.place(at: spot)
                default:
                    break
                }
            }
            if game.status == .won { wins += 1 }
        }
        XCTAssertLessThanOrEqual(wins, 3)
    }
}

/// The tuning bot is the app's own coach, so the hint, the tutorial and
/// the shore ladder share one strategy.
enum TideBot {
    static func winRate(_ shore: TideShore, pools: Int) -> Double {
        var wins = 0
        for seed in 1...pools {
            let game = TideGame(level: TideLevel(kind: .random, shore: shore, seed: UInt64(seed)))
            TideCoach.play(game)
            if game.status == .won { wins += 1 }
        }
        return Double(wins) / Double(pools)
    }
}

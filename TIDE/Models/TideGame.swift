import Foundation
import GameShell
import Observation

/// One pool: the stack, the hand of two, the pool on the shore, the
/// anemones waiting for a colour, and one step of undo. The rules live in
/// `TidePool`; this type owns the turn.
@Observable
final class TideGame {
    enum Status: Equatable {
        case playing
        /// A closed square has more than one free colour: the player picks.
        case choosing
        case won
        /// The tiles ran out first. No fail screen: the tide went out.
        case ebbed
    }

    /// Everything one undo restores.
    struct Turn: Codable, Equatable {
        var pool = TidePool()
        var stack: [TideTile] = []
        var hand: [TideTile] = []
        var pending: [Spot] = []
        var washed = 0
        var selected = 0
    }

    let level: TideLevel
    private(set) var turn = Turn()
    private var undoTurn: Turn?
    private(set) var undoUsed = false

    /// Counts for the view's animations and sounds.
    private(set) var placeToken = 0
    private(set) var bloomToken = 0
    /// The anemone that opened last, for the bloom.
    private(set) var lastBloom: TidePool.Gap?
    private(set) var pulse = HapticPulse()

    init(level: TideLevel) {
        self.level = level
        var stack = level.stack()
        let first = stack.removeFirst()
        turn.pool.place(first, at: .origin)
        turn.stack = stack
        deal()
    }

    // MARK: Reading

    var pool: TidePool { turn.pool }
    var hand: [TideTile] { turn.hand }
    var selected: Int { turn.selected }
    var shore: TideShore { level.shore }
    var anemones: Int { turn.pool.anemoneCount }
    /// Anemones this pool needs.
    var goal: Int { level.colours }
    private(set) var hintUsed = false
    /// The coach's last advice, shown until the next move.
    private(set) var advice: TideAdvice?
    var tilesLeft: Int { turn.stack.count + turn.hand.count }

    var status: Status {
        if turn.pool.anemoneCount >= goal { return .won }
        if !turn.pending.isEmpty { return .choosing }
        if turn.hand.isEmpty { return .ebbed }
        return .playing
    }

    var isOver: Bool { status == .won || status == .ebbed }

    /// Win: anemones plus tiles still in the stack. Out of tiles: anemones.
    var score: Int { anemones + (status == .won ? turn.stack.count : 0) }

    /// The square waiting for a colour, and its choices.
    var choice: (square: Spot, colours: [Creature])? {
        guard let square = turn.pending.first else { return nil }
        return (square, turn.pool.freeColours(of: square))
    }

    var selectedTile: TideTile? {
        turn.hand.indices.contains(turn.selected) ? turn.hand[turn.selected] : nil
    }

    /// Legal spots for the selected tile, the ones that glow.
    var legalSpots: [Spot] {
        guard status == .playing, let tile = selectedTile else { return [] }
        return turn.pool.spots(for: tile)
    }

    /// Legal spots for the selected tile that would close a square.
    var closingSpots: Set<Spot> {
        Set(legalSpots.filter { !turn.pool.wouldClose(at: $0).isEmpty })
    }

    /// Whether the tile not selected could close a square somewhere.
    var otherTileCloses: Bool {
        guard turn.hand.count == 2 else { return false }
        let other = turn.hand[1 - turn.selected]
        return turn.pool.spots(for: other).contains { !turn.pool.wouldClose(at: $0).isEmpty }
    }

    /// No tile in the hand fits anywhere: the player picks one to wash away.
    var mustWash: Bool {
        status == .playing && turn.hand.allSatisfy { turn.pool.spots(for: $0).isEmpty }
    }

    var canUndo: Bool { undoTurn != nil && !isOver }

    // MARK: Moves

    /// Asks the coach for a move and shows it. A hinted pool keeps its
    /// local best but never reaches a leaderboard.
    func hint() {
        guard !isOver, let advice = TideCoach.advice(for: self) else { return }
        hintUsed = true
        self.advice = advice
        if case .place(let index, _) = advice.move, index != turn.selected {
            turn.selected = index
        }
        pulse.play(.tap)
    }

    func select(_ index: Int) {
        guard status == .playing, turn.hand.indices.contains(index), index != turn.selected else { return }
        turn.selected = index
        pulse.play(.tick)
    }

    /// Places the selected tile. The other tile goes to the bottom of the
    /// stack. Closed squares open at once when one colour is free, shut when
    /// none is, and wait for `choose(_:)` when several are.
    @discardableResult
    func place(at spot: Spot) -> Bool {
        guard status == .playing, let tile = selectedTile, turn.pool.fits(tile, at: spot) else { return false }
        undoTurn = turn
        advice = nil
        turn.hand.remove(at: turn.selected)
        turn.stack.append(contentsOf: turn.hand)
        turn.hand = []
        turn.pending = turn.pool.place(tile, at: spot)
        placeToken += 1
        pulse.play(.on)
        resolve()
        return true
    }

    /// Opens the waiting square's anemone in one of its free colours.
    func choose(_ creature: Creature) {
        guard status == .choosing, let square = turn.pending.first,
              turn.pool.freeColours(of: square).contains(creature) else { return }
        turn.pending.removeFirst()
        advice = nil
        bloom(square, creature)
        resolve()
    }

    /// Washes a hand tile away when nothing fits; the other goes to the
    /// bottom of the stack.
    func wash(_ index: Int) {
        guard mustWash, turn.hand.indices.contains(index) else { return }
        undoTurn = turn
        advice = nil
        turn.hand.remove(at: index)
        turn.stack.append(contentsOf: turn.hand)
        turn.hand = []
        turn.washed += 1
        pulse.play(.off)
        deal()
    }

    /// Takes back the last placement or wash, the hand included.
    func undo() {
        guard let undoTurn, !isOver else { return }
        turn = undoTurn
        self.undoTurn = nil
        advice = nil
        undoUsed = true
        pulse.play(.off)
    }

    // MARK: Turn

    private func resolve() {
        while let square = turn.pending.first {
            let free = turn.pool.freeColours(of: square)
            if free.isEmpty {
                turn.pending.removeFirst()
                turn.pool.shut(square)
            } else if free.count == 1 {
                turn.pending.removeFirst()
                bloom(square, free[0])
            } else {
                return
            }
        }
        if status == .won {
            undoTurn = nil
            return
        }
        deal()
    }

    private func bloom(_ square: Spot, _ creature: Creature) {
        turn.pool.open(square, as: creature)
        lastBloom = TidePool.Gap(square: square, creature: creature)
        bloomToken += 1
        pulse.play(.success)
    }

    private func deal() {
        guard turn.hand.isEmpty else { return }
        let count = min(2, turn.stack.count)
        turn.hand = Array(turn.stack.prefix(count))
        turn.stack.removeFirst(count)
        // Start on a tile that fits, so the glow shows a move.
        turn.selected = turn.hand.firstIndex { !turn.pool.spots(for: $0).isEmpty } ?? 0
    }
}

import Foundation

/// Heuristic opponent. One evaluator plus a noise dial is the whole
/// difficulty ladder: the probe held a competent proxy to 44% player
/// wins at noise 0, ~61% at mid noise, 78%+ at high noise.
public struct LineAI: Sendable {
    /// 0 = strongest. Higher values pick worse moves more often.
    public var noise: Double

    public init(noise: Double = 0) {
        self.noise = noise
    }

    public func move(in state: LineState, rng: inout LineRNG) -> LineMove? {
        let moves = state.legalMoves
        guard !moves.isEmpty else { return nil }
        let scored = moves.map { (move: $0, score: score($0, in: state)) }
            .sorted { $0.score > $1.score }
        if noise <= 0 { return scored.first?.move }
        // Softmax-ish: weight falls off with rank, scaled by noise.
        let weights = scored.enumerated().map { index, _ in
            exp(-Double(index) / max(noise, 0.01))
        }
        let total = weights.reduce(0, +)
        var roll = Double(rng.next() % 10_000) / 10_000 * total
        for (index, entry) in scored.enumerated() {
            roll -= weights[index]
            if roll <= 0 { return entry.move }
        }
        return scored.last?.move
    }

    private func score(_ move: LineMove, in state: LineState) -> Double {
        let player = state.turn
        var next = state
        guard next.apply(move) else { return -1_000 }
        if let outcome = next.outcome {
            switch outcome {
            case .headquarters(let winner), .medals(let winner):
                return winner == player ? 1_000 : -1_000
            case .exhausted(let winner):
                return winner == player ? 900 : -900
            }
        }
        var value = 0.0
        // Medals are the race; weight them first.
        value += Double((next.medals[player] ?? 0) - (state.medals[player] ?? 0)) * 120
        // Connected reach is the line's health.
        value += Double(next.connectedBases(for: player).count) * 4
        value -= Double(next.connectedBases(for: player.opponent).count) * 4
        // Occupied bases, with a bonus for cutting: an enemy troop that
        // was connected before and is not now is stranded.
        let enemyConnectedBefore = state.connectedBases(for: player.opponent)
        let enemyConnectedAfter = next.connectedBases(for: player.opponent)
        let stranded = state.occupants.filter { id, troop in
            troop.player == player.opponent
                && enemyConnectedBefore.contains(id)
                && !enemyConnectedAfter.contains(id)
                && next.occupants[id]?.player == player.opponent
        }.count
        value += Double(stranded) * 25
        if case .place(_, let baseID) = move,
           let covered = state.occupants[baseID], covered.player != player {
            value += 15 + Double(covered.strength) * 2
        }
        // Keep strong troops for covering; spend low troops as filler.
        if case .place(let rackIndex, _) = move {
            value -= Double(state.racks[player]?[rackIndex] ?? 0) * 1.5
        }
        if case .draw = move {
            value += (state.racks[player]?.count ?? 0) <= 2 ? 18 : 4
        }
        // Threaten the HQ when close.
        if next.canCaptureHeadquarters(player) { value += 60 }
        return value
    }
}

import Foundation

/// LINE — a supply-line duel.
///
/// One rule: a troop may only stand where it is connected back to your
/// headquarters through bases you occupy. Cover an enemy only with a
/// strictly higher strength. Win by entering the enemy headquarters or
/// by collecting the medal target from enclosed regions.
///
/// The mechanic is a known genre (supply-line / connection duels); the
/// board, names, art and code are ours. See `docs/line.md`.
public enum LinePlayer: Int, CaseIterable, Codable, Sendable {
    case teal = 0
    case red = 1

    public var opponent: LinePlayer { self == .teal ? .red : .teal }
}

public struct LineBase: Identifiable, Hashable, Codable, Sendable {
    public let id: Int
    /// Position in unit space (0...1, 0...1), portrait board.
    public let x: Double
    public let y: Double

    public init(id: Int, x: Double, y: Double) {
        self.id = id
        self.x = x
        self.y = y
    }
}

public struct LineRegion: Identifiable, Hashable, Codable, Sendable {
    public let id: Int
    /// Bases that enclose the region. Occupying all of them claims it.
    public let baseIDs: [Int]
    public let medals: Int

    public init(id: Int, baseIDs: [Int], medals: Int) {
        self.id = id
        self.baseIDs = baseIDs
        self.medals = medals
    }
}

public struct LineBoard: Hashable, Codable, Sendable {
    public let bases: [LineBase]
    /// Undirected adjacency between base ids.
    public let links: [Int: [Int]]
    public let regions: [LineRegion]
    /// Bases adjacent to each player's headquarters.
    public let headquartersLinks: [LinePlayer: [Int]]
    public let medalTarget: Int

    public init(
        bases: [LineBase],
        links: [Int: [Int]],
        regions: [LineRegion],
        headquartersLinks: [LinePlayer: [Int]],
        medalTarget: Int = 3
    ) {
        self.bases = bases
        self.links = links
        self.regions = regions
        self.headquartersLinks = headquartersLinks
        self.medalTarget = medalTarget
    }

    public func base(_ id: Int) -> LineBase? { bases.first { $0.id == id } }

    /// The grey-box board: a portrait network, teal HQ at the bottom,
    /// red HQ at the top, four medal regions. Rotationally symmetric.
    public static let standard: LineBoard = {
        // Rows top (red) to bottom (teal).
        let positions: [(Double, Double)] = [
            (0.22, 0.14), (0.78, 0.14),          // 0, 1   red home row
            (0.22, 0.30), (0.50, 0.24), (0.78, 0.30), // 2, 3, 4
            (0.12, 0.47), (0.50, 0.42), (0.88, 0.47), // 5, 6, 7
            (0.22, 0.64), (0.50, 0.58), (0.78, 0.64), // 8, 9, 10
            (0.22, 0.80), (0.50, 0.76), (0.78, 0.80), // 11, 12, 13
            (0.22, 0.92), (0.78, 0.92),          // 14, 15 teal home row (unused spacing)
        ]
        // Drop the spacing row; keep ids dense.
        let bases = positions.dropLast(2).enumerated().map {
            LineBase(id: $0.offset, x: $0.element.0, y: $0.element.1)
        }
        let edges: [(Int, Int)] = [
            (0, 2), (0, 3), (1, 3), (1, 4),
            (2, 5), (2, 6), (3, 6), (4, 6), (4, 7),
            (5, 8), (6, 8), (6, 9), (6, 10), (7, 10),
            (8, 11), (9, 11), (9, 12), (9, 13), (10, 13),
            (11, 12), (12, 13),
            (2, 3), (3, 4), (8, 9), (9, 10),
        ]
        var links: [Int: [Int]] = [:]
        for (a, b) in edges {
            links[a, default: []].append(b)
            links[b, default: []].append(a)
        }
        let regions = [
            LineRegion(id: 0, baseIDs: [0, 2, 3], medals: 1),
            LineRegion(id: 1, baseIDs: [1, 3, 4], medals: 1),
            LineRegion(id: 2, baseIDs: [5, 6, 8], medals: 1),
            LineRegion(id: 3, baseIDs: [6, 7, 10], medals: 1),
            LineRegion(id: 4, baseIDs: [8, 9, 11], medals: 1),
            LineRegion(id: 5, baseIDs: [9, 10, 13], medals: 1),
            LineRegion(id: 6, baseIDs: [11, 12, 13], medals: 1),
        ]
        return LineBoard(
            bases: bases,
            links: links,
            regions: regions,
            headquartersLinks: [.red: [0, 1], .teal: [11, 13]],
            medalTarget: 3
        )
    }()
}

public struct LineTroop: Hashable, Codable, Sendable {
    public let player: LinePlayer
    public let strength: Int

    public init(player: LinePlayer, strength: Int) {
        self.player = player
        self.strength = strength
    }
}

public enum LineMove: Hashable, Codable, Sendable {
    case draw
    /// Place the rack troop at `rackIndex` on `baseID`.
    case place(rackIndex: Int, baseID: Int)
    /// Place the rack troop on the enemy headquarters.
    case captureHeadquarters(rackIndex: Int)
}

public enum LineOutcome: Hashable, Codable, Sendable {
    case headquarters(LinePlayer)
    case medals(LinePlayer)
    case exhausted(winner: LinePlayer?)
}

public struct LineState: Hashable, Codable, Sendable {
    public var board: LineBoard
    /// Top troop per base id. Covered troops are gone from the game state;
    /// only the top troop occupies a base.
    public var occupants: [Int: LineTroop]
    public var racks: [LinePlayer: [Int]]
    public var supplies: [LinePlayer: [Int]]
    public var medals: [LinePlayer: Int]
    public var claimedRegions: Set<Int>
    public var turn: LinePlayer
    public var outcome: LineOutcome?

    public static let rackLimit = 8
    /// Strengths 1...7, three copies each. No troop effects in v1:
    /// the probe (`studio/line/sim.mjs`) found the line itself carries
    /// the depth, and effects are the one complexity risk.
    public static let deck: [Int] = (1...7).flatMap { Array(repeating: $0, count: 3) }

    public init(board: LineBoard = .standard, seed: UInt64 = 1) {
        var rng = LineRNG(seed: seed)
        var tealSupply = Self.deck.shuffled(using: &rng)
        var redSupply = Self.deck.shuffled(using: &rng)
        // First player starts with 2, second with 4: the probe's
        // rebalance for first-player advantage (51.7 / 48.3).
        let tealRack = Array(tealSupply.prefix(2)); tealSupply.removeFirst(2)
        let redRack = Array(redSupply.prefix(4)); redSupply.removeFirst(4)
        self.board = board
        self.occupants = [:]
        self.racks = [.teal: tealRack, .red: redRack]
        self.supplies = [.teal: tealSupply, .red: redSupply]
        self.medals = [.teal: 0, .red: 0]
        self.claimedRegions = []
        self.turn = .teal
        self.outcome = nil
    }

    // MARK: - Connection

    /// Bases reachable from `player`'s headquarters through bases the
    /// player occupies, plus the headquarters-adjacent bases themselves.
    /// A placement target must be in this set (or be the enemy HQ reached
    /// from an occupied base in it).
    public func connectedBases(for player: LinePlayer) -> Set<Int> {
        var reached: Set<Int> = []
        var frontier = board.headquartersLinks[player] ?? []
        while let id = frontier.popLast() {
            guard !reached.contains(id) else { continue }
            reached.insert(id)
            // The line continues only through bases we occupy.
            if occupants[id]?.player == player {
                frontier.append(contentsOf: board.links[id] ?? [])
            }
        }
        return reached
    }

    /// True when `player` occupies a connected base adjacent to the
    /// enemy headquarters' home bases, i.e. can step onto the HQ.
    /// The HQ is entered from an occupied base linked to it; we model
    /// the HQ as adjacent to its home bases.
    public func canCaptureHeadquarters(_ player: LinePlayer) -> Bool {
        let enemyHome = Set(board.headquartersLinks[player.opponent] ?? [])
        let connected = connectedBases(for: player)
        return enemyHome.contains { id in
            occupants[id]?.player == player && connected.contains(id)
        }
    }

    // MARK: - Legal moves

    public func legalMoves(for player: LinePlayer) -> [LineMove] {
        guard outcome == nil, player == turn else { return [] }
        var moves: [LineMove] = []
        let rack = racks[player] ?? []
        if rack.count < Self.rackLimit, !(supplies[player]?.isEmpty ?? true) {
            moves.append(.draw)
        }
        let connected = connectedBases(for: player)
        for (index, strength) in rack.enumerated() {
            for baseID in connected.sorted() {
                if let top = occupants[baseID] {
                    // Own base: stack freely. Enemy: strictly higher only.
                    if top.player != player, strength <= top.strength { continue }
                }
                moves.append(.place(rackIndex: index, baseID: baseID))
            }
            if canCaptureHeadquarters(player) {
                moves.append(.captureHeadquarters(rackIndex: index))
            }
        }
        return moves
    }

    public var legalMoves: [LineMove] { legalMoves(for: turn) }

    // MARK: - Applying moves

    /// Applies a move if legal. Returns false and changes nothing otherwise:
    /// an illegal move is impossible, not punished.
    @discardableResult
    public mutating func apply(_ move: LineMove) -> Bool {
        guard legalMoves.contains(move) else { return false }
        let player = turn
        switch move {
        case .draw:
            let take = min(2, Self.rackLimit - (racks[player]?.count ?? 0),
                           supplies[player]?.count ?? 0)
            let drawn = Array((supplies[player] ?? []).prefix(take))
            supplies[player]?.removeFirst(take)
            racks[player, default: []].append(contentsOf: drawn)
        case .place(let rackIndex, let baseID):
            let strength = racks[player]![rackIndex]
            racks[player]?.remove(at: rackIndex)
            occupants[baseID] = LineTroop(player: player, strength: strength)
            claimRegions(for: player)
            if (medals[player] ?? 0) >= board.medalTarget {
                outcome = .medals(player)
            }
        case .captureHeadquarters(let rackIndex):
            racks[player]?.remove(at: rackIndex)
            outcome = .headquarters(player)
        }
        if outcome == nil {
            turn = player.opponent
            if legalMoves.isEmpty {
                let teal = medals[.teal] ?? 0
                let red = medals[.red] ?? 0
                // The player who cannot act loses ties.
                let winner: LinePlayer? = teal == red ? turn.opponent
                    : (teal > red ? .teal : .red)
                outcome = .exhausted(winner: winner)
            }
        }
        return true
    }

    private mutating func claimRegions(for player: LinePlayer) {
        for region in board.regions where !claimedRegions.contains(region.id) {
            if region.baseIDs.allSatisfy({ occupants[$0]?.player == player }) {
                claimedRegions.insert(region.id)
                medals[player, default: 0] += region.medals
            }
        }
    }
}

/// Small deterministic RNG so a daily board is a seed, never `.random()`.
public struct LineRNG: RandomNumberGenerator, Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    public mutating func next() -> UInt64 {
        // SplitMix64.
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

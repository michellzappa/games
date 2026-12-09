import Foundation

/// The eight creatures. A creature is also its colour: matching an edge
/// means matching the creature. Shape is the colour-blind backup.
enum Creature: Int, CaseIterable, Codable, Hashable, Identifiable {
    case starfish, shell, crab, shrimp, urchin, bud, seaweed, pearl

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .starfish: "Starfish"
        case .shell: "Shell"
        case .crab: "Crab"
        case .shrimp: "Shrimp"
        case .urchin: "Urchin"
        case .bud: "Anemone bud"
        case .seaweed: "Seaweed"
        case .pearl: "Pearl"
        }
    }
}

/// One edge of a tile, clockwise from the top.
enum Side: Int, CaseIterable, Codable {
    case north, east, south, west

    var opposite: Side { Side(rawValue: (rawValue + 2) % 4)! }

    var dx: Int { self == .east ? 1 : self == .west ? -1 : 0 }
    var dy: Int { self == .south ? 1 : self == .north ? -1 : 0 }
}

/// A stone slab with half a creature on each edge. No rotation: the edges
/// are fixed, and orientation is the puzzle.
struct TideTile: Codable, Hashable, Identifiable {
    let id: Int
    /// North, east, south, west.
    let edges: [Creature]

    func edge(_ side: Side) -> Creature { edges[side.rawValue] }

    /// The stack for one pool: every side carries every colour as evenly as
    /// the count allows, so a north edge always has a south edge to meet.
    /// The order is the shuffle, so the stack is the returned order.
    static func stack(count: Int, colours: Int, using generator: inout some RandomNumberGenerator) -> [TideTile] {
        var sides: [[Int]] = []
        for _ in Side.allCases {
            var column = (0..<count).map { $0 % colours }
            column.shuffle(using: &generator)
            sides.append(column)
        }
        return (0..<count).map { i in
            TideTile(id: i, edges: Side.allCases.map { Creature(rawValue: sides[$0.rawValue][i])! })
        }
    }
}

/// A cell of the open board. The pool grows in every direction, so
/// coordinates are signed and the first tile sits at the origin.
struct Spot: Codable, Hashable, Comparable {
    let x: Int
    let y: Int

    static let origin = Spot(x: 0, y: 0)

    func neighbour(_ side: Side) -> Spot { Spot(x: x + side.dx, y: y + side.dy) }

    static func < (a: Spot, b: Spot) -> Bool { (a.y, a.x) < (b.y, b.x) }
}

/// The tiles on the shore and the anemones that opened. The one judge of
/// a placement: views and bots ask it, never restate it.
struct TidePool: Codable, Equatable {
    /// A closed 2 by 2 square, named by its top-left cell. Its gap holds an
    /// anemone of one colour, or a shut bud when every seam colour was open.
    struct Gap: Codable, Equatable, Hashable {
        let square: Spot
        var creature: Creature?
    }

    private(set) var cells: [Spot: TideTile] = [:]
    private(set) var gaps: [Gap] = []

    var isEmpty: Bool { cells.isEmpty }
    var opened: Set<Creature> { Set(gaps.compactMap(\.creature)) }
    var anemoneCount: Int { gaps.filter { $0.creature != nil }.count }

    func tile(at spot: Spot) -> TideTile? { cells[spot] }

    /// A tile fits an empty cell that touches the pool when every touching
    /// edge shows the same creature. The first tile fits only the origin.
    func fits(_ tile: TideTile, at spot: Spot) -> Bool {
        if cells.isEmpty { return spot == .origin }
        guard cells[spot] == nil else { return false }
        var touching = 0
        for side in Side.allCases {
            guard let other = cells[spot.neighbour(side)] else { continue }
            if other.edge(side.opposite) != tile.edge(side) { return false }
            touching += 1
        }
        return touching > 0
    }

    /// Empty cells that touch the pool, in reading order.
    var frontier: [Spot] {
        if cells.isEmpty { return [.origin] }
        var out = Set<Spot>()
        for spot in cells.keys {
            for side in Side.allCases {
                let n = spot.neighbour(side)
                if cells[n] == nil { out.insert(n) }
            }
        }
        return out.sorted()
    }

    func spots(for tile: TideTile) -> [Spot] {
        frontier.filter { fits(tile, at: $0) }
    }

    /// The four creatures whole across the inner seams of the square whose
    /// top-left cell is `square`, or nil while a cell is empty.
    func seams(of square: Spot) -> [Creature]? {
        guard let a = cells[square],
              let b = cells[Spot(x: square.x + 1, y: square.y)],
              let c = cells[Spot(x: square.x, y: square.y + 1)],
              cells[Spot(x: square.x + 1, y: square.y + 1)] != nil else { return nil }
        return [a.edge(.east), a.edge(.south), b.edge(.south), c.edge(.east)]
    }

    /// Seam colours of a square that have no anemone yet, in creature order.
    func freeColours(of square: Spot) -> [Creature] {
        guard let seams = seams(of: square) else { return [] }
        let used = opened
        return Set(seams).subtracting(used).sorted { $0.rawValue < $1.rawValue }
    }

    /// Squares that a tile at `spot` would complete.
    func squares(closedAt spot: Spot) -> [Spot] {
        [Spot(x: spot.x, y: spot.y), Spot(x: spot.x - 1, y: spot.y),
         Spot(x: spot.x, y: spot.y - 1), Spot(x: spot.x - 1, y: spot.y - 1)]
            .filter { seams(of: $0) != nil }
    }

    /// Squares a tile at the empty `spot` would complete: the other three
    /// cells of the square are already filled.
    func wouldClose(at spot: Spot) -> [Spot] {
        [Spot(x: spot.x, y: spot.y), Spot(x: spot.x - 1, y: spot.y),
         Spot(x: spot.x, y: spot.y - 1), Spot(x: spot.x - 1, y: spot.y - 1)]
            .filter { corner in
                [corner, Spot(x: corner.x + 1, y: corner.y), Spot(x: corner.x, y: corner.y + 1), Spot(x: corner.x + 1, y: corner.y + 1)]
                    .allSatisfy { $0 == spot || cells[$0] != nil }
            }
    }

    /// The edges a tile at `spot` must show: side and creature, for each
    /// touching neighbour.
    func demands(at spot: Spot) -> [(side: Side, creature: Creature)] {
        Side.allCases.compactMap { side in
            cells[spot.neighbour(side)].map { (side, $0.edge(side.opposite)) }
        }
    }

    /// Places a tile and returns the squares it closed, top-left first.
    /// The caller opens each with `open(_:as:)` or `shut(_:)`.
    @discardableResult
    mutating func place(_ tile: TideTile, at spot: Spot) -> [Spot] {
        precondition(fits(tile, at: spot), "illegal placement")
        cells[spot] = tile
        return squares(closedAt: spot).sorted()
    }

    mutating func open(_ square: Spot, as creature: Creature) {
        precondition(freeColours(of: square).contains(creature), "colour not free in this square")
        gaps.append(Gap(square: square, creature: creature))
    }

    mutating func shut(_ square: Spot) {
        gaps.append(Gap(square: square, creature: nil))
    }

    /// Smallest box around the pool, as min and max corners.
    var bounds: (min: Spot, max: Spot) {
        guard !cells.isEmpty else { return (.origin, .origin) }
        let xs = cells.keys.map(\.x), ys = cells.keys.map(\.y)
        return (Spot(x: xs.min()!, y: ys.min()!), Spot(x: xs.max()!, y: ys.max()!))
    }
}

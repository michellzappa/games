import Foundation

/// Builds a case from a generator, so a case is a seed. It never calls
/// `.random()`: every draw goes through the generator it is given.
///
/// The steps: grow rooms, furnish them, place one person per row and
/// column, pick a room of two for the murder, then add true clues until the
/// solver, held to the target tier, solves the case, and drop every clue it
/// does not need.
enum AlibiGenerator {
    struct Spec: Equatable {
        let size: Int
        let rooms: Int
        let theme: AlibiTheme
        /// The hardest rule a case may need, and the least.
        let minTier: Int
        let maxTier: Int
        /// Whole-case attempts before the tier floor is dropped.
        let attempts: Int
    }

    /// Always returns a case. When no attempt meets `minTier`, the last
    /// case that solves within `maxTier` is returned instead.
    static func generate<G: RandomNumberGenerator>(_ spec: Spec, using generator: inout G) -> AlibiCase {
        var fallback: AlibiCase?
        var attempt = 0
        while true {
            attempt += 1
            guard let floor = makeFloor(spec, using: &generator),
                  let (placement, victim) = placePeople(on: floor, using: &generator) else { continue }
            let names = Array(spec.theme.names.shuffled(using: &generator).prefix(spec.size))
            guard let built = chooseClues(floor: floor, names: names, placement: placement, victim: victim, spec: spec, using: &generator) else { continue }
            let tier = AlibiSolver(built).solve(maxTier: spec.maxTier).hardestTier
            if tier >= spec.minTier { return built }
            fallback = built
            if attempt >= spec.attempts, let fallback { return fallback }
        }
    }

    // MARK: Floor

    static func makeFloor<G: RandomNumberGenerator>(_ spec: Spec, using generator: inout G) -> Floor? {
        let size = spec.size
        let cells = size * size
        guard let rooms = growRooms(size: size, count: spec.rooms, using: &generator) else { return nil }
        let kinds = Array(spec.theme.rooms.shuffled(using: &generator).prefix(spec.rooms))

        var furniture = [Furniture?](repeating: nil, count: cells)
        for cell in 0..<cells where Double.random(in: 0..<1, using: &generator) < 0.38 {
            furniture[cell] = kinds[rooms[cell]].furniture.randomElement(using: &generator)
        }

        // Every row and column keeps two cells a person can stand on.
        for line in 0..<(2 * size) {
            let members = (0..<size).map { line < size ? line * size + $0 : $0 * size + (line - size) }
            var blocked = members.filter { furniture[$0]?.blocks == true }.shuffled(using: &generator)
            while size - blocked.count < 2, let cell = blocked.popLast() {
                furniture[cell] = nil
            }
        }

        var windows: CellMask = 0
        for cell in 0..<cells {
            let r = cell / size, c = cell % size
            let edge = r == 0 || c == 0 || r == size - 1 || c == size - 1
            if edge, Double.random(in: 0..<1, using: &generator) < 0.3 { windows |= .cell(cell) }
        }

        return Floor(size: size, rooms: rooms, furniture: furniture, windows: windows, roomNames: kinds.map(\.name), roomPrepositions: kinds.map(\.preposition))
    }

    /// Rooms grow from random seed cells, the smallest room first, so they
    /// stay near the same size. Each room is connected by construction.
    static func growRooms<G: RandomNumberGenerator>(size: Int, count: Int, using generator: inout G) -> [Int]? {
        let cells = size * size
        var rooms = [Int](repeating: -1, count: cells)
        var sizes = [Int](repeating: 1, count: count)
        let seeds = Array((0..<cells).shuffled(using: &generator).prefix(count))
        for (room, cell) in seeds.enumerated() { rooms[cell] = room }

        func neighbors(_ cell: Int) -> [Int] {
            let r = cell / size, c = cell % size
            var result: [Int] = []
            if r > 0 { result.append(cell - size) }
            if r < size - 1 { result.append(cell + size) }
            if c > 0 { result.append(cell - 1) }
            if c < size - 1 { result.append(cell + 1) }
            return result
        }

        var assigned = count
        while assigned < cells {
            var frontiers: [Int: [Int]] = [:]
            for cell in 0..<cells where rooms[cell] >= 0 {
                for next in neighbors(cell) where rooms[next] < 0 {
                    frontiers[rooms[cell], default: []].append(next)
                }
            }
            let smallest = frontiers.keys.map { sizes[$0] }.min()!
            let room = frontiers.keys.filter { sizes[$0] == smallest }.sorted().randomElement(using: &generator)!
            let cell = frontiers[room]!.randomElement(using: &generator)!
            rooms[cell] = room
            sizes[room] += 1
            assigned += 1
        }
        return sizes.min()! >= 3 ? rooms : nil
    }

    // MARK: People

    /// One person per row and column, never on blocking furniture, with
    /// one room that holds exactly two of them. Returns the cell per person
    /// and the victim.
    static func placePeople<G: RandomNumberGenerator>(on floor: Floor, using generator: inout G) -> ([Int], Int)? {
        let size = floor.size
        for _ in 0..<20 {
            var columns = [Int](repeating: -1, count: size)
            var used = Set<Int>()
            func place(_ row: Int, _ generator: inout G) -> Bool {
                if row == size { return true }
                for column in (0..<size).shuffled(using: &generator) where !used.contains(column) {
                    guard floor.standable.contains(cell: row * size + column) else { continue }
                    columns[row] = column
                    used.insert(column)
                    if place(row + 1, &generator) { return true }
                    used.remove(column)
                }
                return false
            }
            guard place(0, &generator) else { return nil }
            let placement = (0..<size).map { $0 * size + columns[$0] }.shuffled(using: &generator)

            var byRoom: [Int: [Int]] = [:]
            for (person, cell) in placement.enumerated() { byRoom[floor.rooms[cell], default: []].append(person) }
            let pairs = byRoom.values.filter { $0.count == 2 }.sorted { $0[0] < $1[0] }
            guard let pair = pairs.randomElement(using: &generator) else { continue }
            let victim = pair.randomElement(using: &generator)!
            return (placement, victim)
        }
        return nil
    }

    // MARK: Clues

    /// Every true clue per person. A tier 1 case gets only one-person cell
    /// clues, because the tier 1 rules read nothing else. No clue puts
    /// someone in the victim's room by name: that would name the murderer.
    static func cluePool(floor: Floor, placement: [Int], victim: Int, maxTier: Int) -> [[Clue]] {
        let people = placement.count
        return (0..<people).map { p in
            let cell = placement[p]
            let room = floor.rooms[cell]
            var pool: [Clue] = [.inRoom(room)]
            for other in 0..<floor.roomCount where other != room { pool.append(.notInRoom(other)) }
            if let kind = floor.furniture[cell], !kind.blocks { pool.append(.onFurniture(kind)) }
            // Furniture order, never Set order: a Set iterates in a different
            // order in every process, which would change the case a seed makes.
            let beside = floor.neighbors(cell).compactMap { floor.furniture[$0] }
            for kind in Furniture.allCases where beside.contains(kind) {
                pool.append(.besideFurniture(kind))
            }
            if floor.windows.contains(cell: cell) { pool.append(.byWindow) }
            if floor.corners.contains(cell: cell) { pool.append(.inCorner) }
            guard maxTier >= 2 else { return pool }

            let others = placement.filter { floor.rooms[$0] == room }.count - 1
            pool.append(others == 0 ? .alone : .inCompany(others))
            for q in 0..<people where q != p {
                let other = placement[q]
                if floor.rooms[other] == room {
                    if p != victim && q != victim { pool.append(.sameRoom(q)) }
                } else {
                    pool.append(.otherRoom(q))
                }
                if floor.row(cell) < floor.row(other) { pool.append(.northOf(q)) }
                if floor.column(cell) < floor.column(other) { pool.append(.westOf(q)) }
                if Clue.diagonalTo(q).pairHolds(cell, other, on: floor) { pool.append(.diagonalTo(q)) }
            }
            return pool
        }
    }

    static let maxCluesPerPerson = 3

    static func chooseClues<G: RandomNumberGenerator>(
        floor: Floor, names: [String], placement: [Int], victim: Int, spec: Spec, using generator: inout G
    ) -> AlibiCase? {
        let pool = cluePool(floor: floor, placement: placement, victim: victim, maxTier: spec.maxTier)
        // Clues are added against tier 1 and 2 only, which is fast; the
        // drop pass then uses the full tier, which leaves the hard steps.
        let buildTier = min(spec.maxTier, 2)
        var clues = pool.map { [$0.randomElement(using: &generator)!] }

        func build(_ clues: [[Clue]]) -> AlibiCase {
            AlibiCase(floor: floor, names: names, victim: victim, clues: clues, solution: placement)
        }
        func remaining(_ clues: [[Clue]]) -> Int {
            AlibiSolver(build(clues)).solve(maxTier: buildTier).domains.reduce(0) { $0 + $1.nonzeroBitCount }
        }

        // Add the clue that leaves the fewest cells open, from a few
        // candidates drawn at random, until the case solves.
        var left = remaining(clues)
        while left > placement.count {
            let candidates = (0..<placement.count)
                .filter { clues[$0].count < maxCluesPerPerson }
                .flatMap { p in pool[p].filter { !clues[p].contains($0) }.map { (p, $0) } }
            guard !candidates.isEmpty else { return nil }
            var best: (Int, Clue, Int)?
            for (p, clue) in candidates.shuffled(using: &generator).prefix(10) {
                var trial = clues
                trial[p].append(clue)
                let score = remaining(trial)
                if best == nil || score < best!.2 { best = (p, clue, score) }
            }
            guard let (p, clue, score) = best, score < left else {
                // No sampled clue helps; add one at random and go on.
                let (p, clue) = candidates.randomElement(using: &generator)!
                clues[p].append(clue)
                left = remaining(clues)
                continue
            }
            clues[p].append(clue)
            left = score
        }

        // Drop every clue the case does not need.
        let order = clues.enumerated().flatMap { p, list in list.map { (p, $0) } }.shuffled(using: &generator)
        for (p, clue) in order where clues[p].count > 1 {
            var trial = clues
            trial[p].removeAll { $0 == clue }
            if AlibiSolver(build(trial)).solve(maxTier: spec.maxTier).solved { clues = trial }
        }

        let result = build(clues.map { $0.sorted(by: displayOrder) })
        return AlibiSolver(result).solve(maxTier: spec.maxTier).solved ? result : nil
    }

    /// Cell clues first, then counts, then clues about another person.
    private static func displayOrder(_ a: Clue, _ b: Clue) -> Bool {
        func rank(_ clue: Clue) -> Int {
            if clue.partner != nil { return 2 }
            if clue.company != nil { return 1 }
            return 0
        }
        return rank(a) < rank(b)
    }
}

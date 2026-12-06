import Foundation

/// What the clues prove, one human step at a time. The solver is the one
/// source for hints, for a case's difficulty, and for the generator's
/// check that a case solves by reasoning alone. Every step only removes
/// cells that cannot hold a person, so a case it solves has one answer.
///
/// State is one cell mask per person: the cells that person can still
/// stand on. The player's marks never feed it.
struct AlibiSolver {
    enum Rule: Int, Comparable, CaseIterable {
        case clueFilter, placed, lastInLine
        case lockedLine, pairClue, roomCount
        case closedGroup, whatIf

        /// 1 is a first case; 3 needs a group or a what-if.
        var tier: Int {
            switch self {
            case .clueFilter, .placed, .lastInLine: 1
            case .lockedLine, .pairClue, .roomCount: 2
            case .closedGroup, .whatIf: 3
            }
        }

        static func < (a: Rule, b: Rule) -> Bool { a.rawValue < b.rawValue }
    }

    enum Line: Hashable {
        case row(Int)
        case column(Int)
    }

    /// One step: what it removes and why.
    struct Deduction: Equatable {
        let rule: Rule
        /// The person the step is about (the clue owner, the placed or
        /// locked person, the person in the what-if).
        let subject: Int?
        /// The people of a closed group.
        var group: [Int] = []
        var groupByRow = true
        let clue: Clue?
        let line: Line?
        /// Cells removed, per person.
        let removals: [Int: CellMask]
        /// For a what-if: the person left with nowhere to go, if one.
        var stranded: Int? = nil
    }

    struct Report {
        var solved: Bool
        var hardestTier: Int
        var steps: [Deduction]
        var domains: [CellMask]
    }

    let alibi: AlibiCase
    private let floor: Floor
    private let n: Int

    init(_ alibi: AlibiCase) {
        self.alibi = alibi
        floor = alibi.floor
        n = alibi.people
    }

    /// Every person may stand on any cell without blocking furniture.
    var start: [CellMask] {
        Array(repeating: floor.standable, count: n)
    }

    // MARK: Solving

    /// Applies the lowest step that removes something, until every person
    /// has one cell or nothing more is provable within `maxTier`.
    func solve(maxTier: Int = 3, from domains: [CellMask]? = nil) -> Report {
        var state = domains ?? start
        var steps: [Deduction] = []
        var hardest = 0
        while !isSolved(state), let step = deduce(state, maxTier: maxTier) {
            apply(step, to: &state)
            hardest = max(hardest, step.rule.tier)
            steps.append(step)
            if state.contains(0) { break }
        }
        return Report(solved: isSolved(state), hardestTier: hardest, steps: steps, domains: state)
    }

    func isSolved(_ domains: [CellMask]) -> Bool {
        domains.allSatisfy { $0.nonzeroBitCount == 1 }
    }

    func apply(_ step: Deduction, to domains: inout [CellMask]) {
        for (person, removed) in step.removals {
            domains[person] &= ~removed
        }
    }

    /// The first step, lowest rule first, that removes at least one cell.
    func deduce(_ d: [CellMask], maxTier: Int = 3) -> Deduction? {
        for rule in Rule.allCases where rule.tier <= maxTier {
            if let step = find(rule, in: d) { return step }
        }
        return nil
    }

    private func find(_ rule: Rule, in d: [CellMask]) -> Deduction? {
        switch rule {
        case .clueFilter: clueFilter(d)
        case .placed: placed(d)
        case .lastInLine: lastInLine(d)
        case .lockedLine: lockedLine(d)
        case .pairClue: pairClue(d)
        case .roomCount: roomCount(d)
        case .closedGroup: closedGroup(d)
        case .whatIf: whatIf(d)
        }
    }

    // MARK: Tier 1

    private func clueFilter(_ d: [CellMask]) -> Deduction? {
        for p in 0..<n {
            for clue in alibi.clues[p] {
                guard let mask = floor.mask(for: clue) else { continue }
                let removed = d[p] & ~mask
                if removed != 0 {
                    return Deduction(rule: .clueFilter, subject: p, clue: clue, line: nil, removals: [p: removed])
                }
            }
        }
        return nil
    }

    private func placed(_ d: [CellMask]) -> Deduction? {
        for p in 0..<n where d[p].nonzeroBitCount == 1 {
            let lines = floor.lines(through: d[p].trailingZeroBitCount)
            var removals: [Int: CellMask] = [:]
            for q in 0..<n where q != p && d[q] & lines != 0 {
                removals[q] = d[q] & lines
            }
            if !removals.isEmpty {
                return Deduction(rule: .placed, subject: p, clue: nil, line: nil, removals: removals)
            }
        }
        return nil
    }

    private func lastInLine(_ d: [CellMask]) -> Deduction? {
        for line in allLines {
            let mask = self.mask(line)
            let candidates = (0..<n).filter { d[$0] & mask != 0 }
            if candidates.count == 1, let p = candidates.first, d[p] & ~mask != 0 {
                return Deduction(rule: .lastInLine, subject: p, clue: nil, line: line, removals: [p: d[p] & ~mask])
            }
        }
        return nil
    }

    // MARK: Tier 2

    private func lockedLine(_ d: [CellMask]) -> Deduction? {
        for p in 0..<n where d[p].nonzeroBitCount > 1 {
            for line in allLines where d[p] & ~mask(line) == 0 {
                let lineMask = mask(line)
                var removals: [Int: CellMask] = [:]
                for q in 0..<n where q != p && d[q] & lineMask != 0 {
                    removals[q] = d[q] & lineMask
                }
                if !removals.isEmpty {
                    return Deduction(rule: .lockedLine, subject: p, clue: nil, line: line, removals: removals)
                }
            }
        }
        return nil
    }

    /// Two-person clues, both ways: a cell stays only while the partner
    /// has a cell that agrees with it and does not share its row or column.
    private func pairClue(_ d: [CellMask]) -> Deduction? {
        for (p, clue) in alibi.allClues {
            guard let q = clue.partner else { continue }
            var removals: [Int: CellMask] = [:]
            let keepP = supported(d[p], by: d[q]) { clue.pairHolds($0, $1, on: floor) }
            if keepP != d[p] { removals[p] = d[p] & ~keepP }
            let keepQ = supported(d[q], by: d[p]) { clue.pairHolds($1, $0, on: floor) }
            if keepQ != d[q] { removals[q] = d[q] & ~keepQ }
            if !removals.isEmpty {
                return Deduction(rule: .pairClue, subject: p, clue: clue, line: nil, removals: removals)
            }
        }
        return nil
    }

    private func supported(_ cells: CellMask, by partner: CellMask, _ holds: (Int, Int) -> Bool) -> CellMask {
        var keep: CellMask = 0
        for a in cells.cells {
            let free = partner & ~floor.lines(through: a)
            if free.cells.contains(where: { holds(a, $0) }) { keep |= .cell(a) }
        }
        return keep
    }

    /// The count clues and the murder rule. For an owner who must have k
    /// others in the room: a room is out when more than k others must be
    /// there or fewer than k others can be. When the owner is fixed in a
    /// room, a full room shuts out the rest, and a room that needs every
    /// possible visitor pulls them in.
    private func roomCount(_ d: [CellMask]) -> Deduction? {
        for (owner, k, clue) in countRules {
            // Cells of the owner whose room cannot hold exactly k others.
            var removed: CellMask = 0
            for room in 0..<floor.roomCount where d[owner] & floor.roomMasks[room] != 0 {
                let forced = forcedIn(room, d, except: owner)
                let possible = possibleIn(room, d, except: owner)
                if forced.count > k || possible.count < k {
                    removed |= d[owner] & floor.roomMasks[room]
                }
            }
            if removed != 0 {
                return Deduction(rule: .roomCount, subject: owner, clue: clue, line: nil, removals: [owner: removed])
            }

            // The owner's room is known.
            guard let room = onlyRoom(d[owner]) else { continue }
            let roomMask = floor.roomMasks[room]
            let forced = forcedIn(room, d, except: owner)
            let possible = possibleIn(room, d, except: owner)
            var removals: [Int: CellMask] = [:]
            if forced.count == k {
                for q in possible where !forced.contains(q) {
                    removals[q] = d[q] & roomMask
                }
            } else if possible.count == k {
                for q in possible where d[q] & ~roomMask != 0 {
                    removals[q] = d[q] & ~roomMask
                }
            }
            if !removals.isEmpty {
                return Deduction(rule: .roomCount, subject: owner, clue: clue, line: nil, removals: removals)
            }
        }
        return nil
    }

    /// (owner, others in the room, clue). The murder rule is the victim
    /// with one other; its clue is nil.
    private var countRules: [(Int, Int, Clue?)] {
        var rules: [(Int, Int, Clue?)] = [(alibi.victim, 1, nil)]
        for (owner, clue) in alibi.allClues {
            if let k = clue.company { rules.append((owner, k, clue)) }
        }
        return rules
    }

    private func forcedIn(_ room: Int, _ d: [CellMask], except owner: Int) -> [Int] {
        (0..<n).filter { $0 != owner && d[$0] & ~floor.roomMasks[room] == 0 }
    }

    private func possibleIn(_ room: Int, _ d: [CellMask], except owner: Int) -> [Int] {
        (0..<n).filter { $0 != owner && d[$0] & floor.roomMasks[room] != 0 }
    }

    private func onlyRoom(_ cells: CellMask) -> Int? {
        let rooms = Set(cells.cells.map { floor.rooms[$0] })
        return rooms.count == 1 ? rooms.first : nil
    }

    // MARK: Tier 3

    /// k people whose cells cover only k rows (or columns) fill those lines.
    private func closedGroup(_ d: [CellMask]) -> Deduction? {
        let open = (0..<n).filter { d[$0].nonzeroBitCount > 1 }
        guard open.count >= 3 else { return nil }
        for byRow in [true, false] {
            let lines: [[Int]] = (0..<n).map { p in
                Array(Set(d[p].cells.map { byRow ? floor.row($0) : floor.column($0) }))
            }
            for subset in 1..<(1 << open.count) {
                let size = subset.nonzeroBitCount
                guard size >= 2, size <= open.count - 1 else { continue }
                let group = open.enumerated().filter { subset & (1 << $0.offset) != 0 }.map(\.element)
                let covered = Set(group.flatMap { lines[$0] })
                guard covered.count == size else { continue }
                var mask: CellMask = 0
                for line in covered { mask |= byRow ? floor.rowMasks[line] : floor.columnMasks[line] }
                var removals: [Int: CellMask] = [:]
                for q in 0..<n where !group.contains(q) && d[q] & mask != 0 {
                    removals[q] = d[q] & mask
                }
                if !removals.isEmpty {
                    var step = Deduction(rule: .closedGroup, subject: group.first, clue: nil, line: nil, removals: removals)
                    step.group = group
                    step.groupByRow = byRow
                    return step
                }
            }
        }
        return nil
    }

    /// Put one person on one cell and follow the tier 1 and 2 steps. When
    /// someone is left with no cell, or a row or column with nobody, the
    /// cell is out. Only people with few cells left are tried, fewest
    /// first: that is the what-if a person would try, and it keeps the
    /// search fast.
    static let whatIfLimit = 4

    private func whatIf(_ d: [CellMask]) -> Deduction? {
        let open = (0..<n).filter { (2...Self.whatIfLimit).contains(d[$0].nonzeroBitCount) }
        for p in open.sorted(by: { d[$0].nonzeroBitCount < d[$1].nonzeroBitCount }) {
            for cell in d[p].cells {
                var trial = d
                trial[p] = .cell(cell)
                if let stranded = contradiction(after: &trial) {
                    var step = Deduction(rule: .whatIf, subject: p, clue: nil, line: nil, removals: [p: .cell(cell)])
                    step.stranded = stranded >= 0 ? stranded : nil
                    return step
                }
            }
        }
        return nil
    }

    /// Runs tier 1 and 2 to a fixed point. Returns the stranded person, -1
    /// for an empty line, or nil when nothing breaks.
    private func contradiction(after d: inout [CellMask]) -> Int? {
        while true {
            if let empty = d.firstIndex(of: 0) { return empty }
            for line in allLines where !(0..<n).contains(where: { d[$0] & mask(line) != 0 }) {
                return -1
            }
            guard let step = deduce(d, maxTier: 2) else { return nil }
            apply(step, to: &d)
        }
    }

    // MARK: Lines

    private var allLines: [Line] {
        (0..<floor.size).map(Line.row) + (0..<floor.size).map(Line.column)
    }

    private func mask(_ line: Line) -> CellMask {
        switch line {
        case .row(let r): floor.rowMasks[r]
        case .column(let c): floor.columnMasks[c]
        }
    }

    // MARK: Uniqueness

    /// Placements that satisfy every rule, counted up to `limit`. A plain
    /// search, independent of the human steps above.
    func countSolutions(limit: Int = 2) -> Int {
        var placement = [Int?](repeating: nil, count: n)
        var count = 0
        let domains = (0..<n).map { p in
            alibi.clues[p].reduce(floor.standable) { cells, clue in floor.mask(for: clue).map { cells & $0 } ?? cells }
        }
        let order = (0..<n).sorted { domains[$0].nonzeroBitCount < domains[$1].nonzeroBitCount }
        var usedRows = 0, usedColumns = 0

        func search(_ index: Int) {
            if count >= limit { return }
            if index == order.count {
                if AlibiRules.conflicts(in: alibi, placement: placement).isEmpty { count += 1 }
                return
            }
            let p = order[index]
            for cell in domains[p].cells {
                let r = floor.row(cell), c = floor.column(cell)
                guard usedRows & (1 << r) == 0, usedColumns & (1 << c) == 0 else { continue }
                placement[p] = cell
                if AlibiRules.conflicts(in: alibi, placement: placement).isEmpty {
                    usedRows |= 1 << r
                    usedColumns |= 1 << c
                    search(index + 1)
                    usedRows &= ~(1 << r)
                    usedColumns &= ~(1 << c)
                }
                placement[p] = nil
                if count >= limit { return }
            }
        }
        search(0)
        return count
    }

    // MARK: Text

    /// One line for a step, in the case's words.
    func text(_ step: Deduction) -> String {
        let names = alibi.names
        let who = step.subject.map { names[$0] } ?? "Someone"
        switch step.rule {
        case .clueFilter:
            return step.clue.map { "\(alibi.text($0, of: step.subject!)) Cross out the cells where that cannot be true." } ?? who
        case .placed:
            return "\(who) has only one place left, so nobody else shares that row or column."
        case .lastInLine:
            return "Only \(who) can still go in \(lineName(step.line!)), so \(who) must be there."
        case .lockedLine:
            return "\(who) must be in \(lineName(step.line!)), so nobody else can be."
        case .pairClue:
            return "\(alibi.text(step.clue!, of: step.subject!)) Check which cells still work for both of them."
        case .roomCount:
            if let clue = step.clue {
                return "\(alibi.text(clue, of: step.subject!)) Count who can still be in each room."
            }
            return "\(names[alibi.victim]) is the victim, so exactly one other person was in that room. Count who can still be there."
        case .closedGroup:
            let list = ListFormatter.localizedString(byJoining: step.group.map { names[$0] })
            let lines = step.groupByRow ? "rows" : "columns"
            return "\(list) fill \(step.group.count) \(lines) between them, so nobody else can be in those \(lines)."
        case .whatIf:
            if let stranded = step.stranded {
                return "If \(who) stood there, \(names[stranded]) would have nowhere to go."
            }
            return "If \(who) stood there, a row or column would be left empty."
        }
    }

    private func lineName(_ line: Line) -> String {
        switch line {
        case .row(let r): "row \(r + 1)"
        case .column(let c): "column \(c + 1)"
        }
    }
}

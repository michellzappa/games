import Foundation
import GameShell
import Observation

/// One case in play: where the player put each person, the crossed-out
/// cells, undo, the clock and hints. Rules live in
/// `AlibiRules` and `AlibiSolver`; this type only keeps the run.
@Observable
final class AlibiGame {
    enum Phase: Equatable {
        case placing
        /// Every person stands and no rule breaks. The case has one
        /// answer, so this is it: the killer is the other person in the
        /// victim's room, and the game shows them.
        case solved
    }

    /// A hint in two steps: first the reason and the person, then the cell.
    struct Hint: Equatable {
        let person: Int
        let cell: Int
        let text: String
        var showsCell = false
    }

    let level: AlibiLevel
    let alibi: AlibiCase

    private(set) var placement: [Int?]
    private(set) var crosses: CellMask = 0
    /// The person in hand. A case opens with the first person picked up,
    /// matching the open case file, so the first tap on the map places them.
    var selected: Int? = 0
    /// Whose case file is open: the last person picked up, tapped or
    /// named by a hint. Only one file shows at a time.
    var reading = 0
    private(set) var phase: Phase = .placing
    private(set) var hint: Hint?
    private(set) var hintUsed = false
    /// Changes on every move, for sound and haptics.
    private(set) var moveToken = 0
    /// The haptic for the last move, by its house name (`docs/haptics.md`).
    private(set) var haptic = HapticPulse()

    private var history: [([Int?], CellMask)] = []
    private var startInstant: ContinuousClock.Instant?
    private var endInstant: ContinuousClock.Instant?

    init(level: AlibiLevel, alibi: AlibiCase) {
        self.level = level
        self.alibi = alibi
        placement = Array(repeating: nil, count: alibi.people)
    }

    // MARK: Reading the board

    var conflicts: [AlibiRules.Conflict] {
        AlibiRules.conflicts(in: alibi, placement: placement)
    }

    var conflictPeople: Set<Int> { Set(conflicts.map(\.person)) }

    /// People who share a row or a column with someone.
    var houseRulePeople: Set<Int> { Set(conflicts.filter(\.kind.isHouseRule).map(\.person)) }
    /// People who break one of their clues, or the victim when the murder
    /// rule breaks.
    var cluePeople: Set<Int> { Set(conflicts.filter { !$0.kind.isHouseRule }.map(\.person)) }

    /// The rows and columns two people share, for the board to mark.
    var sharedLines: CellMask {
        conflicts.reduce(CellMask(0)) { mask, conflict in
            guard let cell = placement[conflict.person] else { return mask }
            switch conflict.kind {
            case .sharedRow: return mask | alibi.floor.rowMasks[alibi.floor.row(cell)]
            case .sharedColumn: return mask | alibi.floor.columnMasks[alibi.floor.column(cell)]
            default: return mask
            }
        }
    }

    /// The first broken row or column rule, in one line.
    var houseRuleText: String? {
        conflicts.first(where: \.kind.isHouseRule).map { AlibiRules.text($0, in: alibi) }
    }

    /// The first broken clue or murder rule, in one line.
    var clueText: String? {
        guard let conflict = conflicts.first(where: { !$0.kind.isHouseRule }) else { return nil }
        if case .clue(let clue) = conflict.kind { return alibi.text(clue, of: conflict.person) }
        return AlibiRules.text(conflict, in: alibi)
    }

    /// The first broken rule, in one line.
    var conflictText: String? { houseRuleText ?? clueText }

    /// The clues of `person` that the board already proves wrong.
    func brokenClues(of person: Int) -> [Clue] {
        conflicts.compactMap { conflict in
            guard conflict.person == person, case .clue(let clue) = conflict.kind else { return nil }
            return clue
        }
    }

    /// Why the last tap put nobody down: the cell holds furniture nobody
    /// can stand on. Cleared by the next move or selection.
    private(set) var refusal: String?

    func occupant(of cell: Int) -> Int? {
        placement.firstIndex(of: cell)
    }

    var canUndo: Bool { !history.isEmpty && phase == .placing }

    func elapsed(now: ContinuousClock.Instant = .now) -> TimeInterval {
        guard let startInstant else { return 0 }
        let end = endInstant ?? now
        let duration = end - startInstant
        return Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
    }

    var centiseconds: Int { Int((elapsed() * 100).rounded()) }

    /// 3 with no hint, 2 with one.
    var stars: Int { hintUsed ? 2 : 3 }

    // MARK: Moves

    /// With a person selected, a tap puts them there (or takes them off,
    /// on their own cell). With nobody selected, a tap on a person selects
    /// them and a tap on an empty cell crosses it out or clears the cross.
    func tap(_ cell: Int) {
        guard phase == .placing else { return }
        if let person = selected {
            // Tapping where the person already stands puts them down
            // again. Taking someone off the map is its own action
            // (`remove`: Back to roster, or a long press).
            if placement[person] != cell {
                place(person, at: cell)
                if refusal != nil { return }
            } else {
                haptic.play(.tick)
            }
            selected = nil
        } else if let person = occupant(of: cell) {
            selected = person
            reading = person
            haptic.play(.tick)
        } else {
            record()
            crosses ^= .cell(cell)
            moveToken += 1
            haptic.play(crosses.contains(cell: cell) ? .on : .off)
        }
    }

    /// Clears a cell: the person goes back to the tray, a cross goes away.
    func clear(_ cell: Int) {
        guard phase == .placing else { return }
        if let person = occupant(of: cell) {
            remove(person)
        } else if crosses.contains(cell: cell) {
            record()
            crosses &= ~CellMask.cell(cell)
            moveToken += 1
            haptic.play(.off)
        }
    }

    func select(_ person: Int) {
        refusal = nil
        reading = person
        guard phase == .placing else { return }
        selected = selected == person ? nil : person
        haptic.play(.tick)
    }

    func place(_ person: Int, at cell: Int) {
        guard phase == .placing else { return }
        // Blocking furniture is never a place to stand, so the map refuses
        // it instead of letting the person land and then flagging them.
        // The person stays in hand for the next tap.
        if let kind = alibi.floor.furniture[cell], kind.blocks {
            refusal = "Nobody can stand on \(kind.noun)."
            selected = person
            haptic.play(.warning)
            return
        }
        refusal = nil
        record()
        if let other = occupant(of: cell), other != person { placement[other] = nil }
        placement[person] = cell
        crosses &= ~CellMask.cell(cell)
        if startInstant == nil { startInstant = .now }
        afterMove()
        if phase == .solved {
            haptic.play(.success)
        } else {
            haptic.play(conflicts.contains { $0.person == person } ? .warning : .on)
        }
    }

    func remove(_ person: Int) {
        guard phase == .placing, placement[person] != nil else { return }
        record()
        placement[person] = nil
        if selected == person { selected = nil }
        afterMove()
        haptic.play(.off)
    }

    func undo() {
        guard canUndo, let last = history.popLast() else { return }
        // Undo plays the opposite of the move it takes back.
        let marks = placement.compactMap { $0 }.count + crosses.nonzeroBitCount
        (placement, crosses) = last
        hint = nil
        moveToken += 1
        haptic.play(placement.compactMap { $0 }.count + crosses.nonzeroBitCount < marks ? .off : .on)
    }

    /// Clears the board. The clock and the hint count stay.
    func restart() {
        guard phase == .placing else { return }
        record()
        placement = Array(repeating: nil, count: alibi.people)
        crosses = 0
        hint = nil
        moveToken += 1
        haptic.play(.off)
    }

    private func record() {
        history.append((placement, crosses))
    }

    private func afterMove() {
        refusal = nil
        hint = nil
        moveToken += 1
        if !placement.contains(nil), conflicts.isEmpty {
            endInstant = .now
            phase = .solved
            selected = nil
        }
    }

    // MARK: Hints

    /// The first tap shows the reason and the person; the second shows the
    /// cell. Returns false when nothing is left to hint.
    @discardableResult
    func requestHint() -> Bool {
        guard phase == .placing else { return false }
        if var current = hint, !current.showsCell {
            current.showsCell = true
            hint = current
            haptic.play(.tap)
            return true
        }
        guard let next = nextHint() else { return false }
        hint = next
        reading = next.person
        hintUsed = true
        haptic.play(.tap)
        return true
    }

    /// A broken rule on the board comes first. Otherwise the solver runs
    /// from the start, and the first step that rules out where someone
    /// stands, or leaves someone one cell the player has not used, is the
    /// hint.
    private func nextHint() -> Hint? {
        if let conflict = conflicts.first, let cell = placement[conflict.person] {
            return Hint(person: conflict.person, cell: cell, text: AlibiRules.text(conflict, in: alibi))
        }
        let solver = AlibiSolver(alibi)
        var domains = solver.start
        while let step = solver.deduce(domains) {
            solver.apply(step, to: &domains)
            for p in 0..<alibi.people {
                if let cell = placement[p], !domains[p].contains(cell: cell) {
                    return Hint(person: p, cell: cell, text: solver.text(step) + " \(alibi.names[p]) cannot stand where they are.")
                }
            }
            for p in 0..<alibi.people where domains[p].nonzeroBitCount == 1 {
                let cell = domains[p].trailingZeroBitCount
                if placement[p] != cell {
                    return Hint(person: p, cell: cell, text: solver.text(step))
                }
            }
            if solver.isSolved(domains) { break }
        }
        return nil
    }
}

extension AlibiGame {
    /// App Store screenshots only. With `-ALIBIScreenshotMode` and
    /// `-ALIBIScreenshotPlace <n|all>`, a new case opens with people already
    /// at their solution cells: all but `n` of them, or everyone (the solved
    /// case). Without both arguments this does nothing.
    static func stageForScreenshot(_ game: AlibiGame) {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains("-ALIBIScreenshotMode"),
              let value = UserDefaults.standard.string(forKey: "ALIBIScreenshotPlace") else { return }
        let open = (0..<game.alibi.people).filter { game.placement[$0] == nil }
        let leave = value == "all" ? 0 : max(0, Int(value) ?? 0)
        for person in open.dropLast(min(leave, open.count)) {
            game.place(person, at: game.alibi.solution[person])
        }
        if let next = open.dropFirst(open.count - min(leave, open.count)).first { game.select(next) }
    }
}

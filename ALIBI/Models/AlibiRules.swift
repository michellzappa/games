import Foundation

/// The rules of a placement, judged on what is on the board only. A
/// conflict names the rule that broke; it never compares a placement with
/// the hidden answer. The game's conflict lines and the solution count both
/// read this one judge.
enum AlibiRules {
    struct Conflict: Equatable, Hashable {
        enum Kind: Equatable, Hashable {
            case sharedRow(Int)
            case sharedColumn(Int)
            case blocked(Furniture)
            case clue(Clue)
            case murderRule

            /// The grid's own rules (a shared row or column, standing on
            /// blocking furniture), as against what the clues and the
            /// murder say. The board and the status line show the two
            /// sets differently.
            var isHouseRule: Bool {
                switch self {
                case .sharedRow, .sharedColumn, .blocked: true
                case .clue, .murderRule: false
                }
            }
        }

        /// The person the conflict is about.
        let person: Int
        let kind: Kind
    }

    /// Every rule a placement breaks. `placement[p]` is nil while person p
    /// is off the board. Count rules wait for the whole board when they
    /// could still come true.
    static func conflicts(in alibi: AlibiCase, placement: [Int?]) -> [Conflict] {
        let floor = alibi.floor
        var result: [Conflict] = []
        let complete = !placement.contains(nil)

        for p in 0..<alibi.people {
            guard let cell = placement[p] else { continue }
            if let kind = floor.furniture[cell], kind.blocks {
                result.append(Conflict(person: p, kind: .blocked(kind)))
            }
            for q in 0..<alibi.people where q != p {
                guard let other = placement[q] else { continue }
                if floor.row(other) == floor.row(cell) { result.append(Conflict(person: p, kind: .sharedRow(q))) }
                if floor.column(other) == floor.column(cell) { result.append(Conflict(person: p, kind: .sharedColumn(q))) }
            }
            for clue in alibi.clues[p] {
                if !holds(clue, owner: p, in: alibi, placement: placement, complete: complete) {
                    result.append(Conflict(person: p, kind: .clue(clue)))
                }
            }
        }

        if let cell = placement[alibi.victim] {
            let others = occupants(of: floor.rooms[cell], placement: placement, floor: floor) - 1
            if others > 1 || (complete && others != 1) {
                result.append(Conflict(person: alibi.victim, kind: .murderRule))
            }
        }
        return result
    }

    /// False only when the board already proves the clue wrong.
    static func holds(_ clue: Clue, owner: Int, in alibi: AlibiCase, placement: [Int?], complete: Bool) -> Bool {
        let floor = alibi.floor
        guard let cell = placement[owner] else { return true }
        if let mask = floor.mask(for: clue) {
            return mask.contains(cell: cell)
        }
        if let k = clue.company {
            let others = occupants(of: floor.rooms[cell], placement: placement, floor: floor) - 1
            return complete ? others == k : others <= k
        }
        if let partner = clue.partner {
            guard let other = placement[partner] else { return true }
            return clue.pairHolds(cell, other, on: floor)
        }
        return true
    }

    static func occupants(of room: Int, placement: [Int?], floor: Floor) -> Int {
        placement.reduce(0) { count, cell in
            guard let cell, floor.rooms[cell] == room else { return count }
            return count + 1
        }
    }

    /// One line for a conflict, in the case's words.
    static func text(_ conflict: Conflict, in alibi: AlibiCase) -> String {
        let name = alibi.names[conflict.person]
        switch conflict.kind {
        case .sharedRow(let q): return "\(name) and \(alibi.names[q]) are in the same row."
        case .sharedColumn(let q): return "\(name) and \(alibi.names[q]) are in the same column."
        case .blocked(let kind): return "Nobody can stand on \(kind.noun)."
        case .clue(let clue): return "Clue broken: \(alibi.text(clue, of: conflict.person))"
        case .murderRule: return "The victim's room must hold exactly two people: \(name) and the murderer."
        }
    }

    /// The person alone with the victim, once every person stands. Nil
    /// while the board is incomplete or the murder rule does not hold.
    static func accused(in alibi: AlibiCase, placement: [Int?]) -> Int? {
        guard !placement.contains(nil), let victimCell = placement[alibi.victim] else { return nil }
        let room = alibi.floor.rooms[victimCell]
        let others = (0..<alibi.people).filter { $0 != alibi.victim && alibi.floor.rooms[placement[$0]!] == room }
        return others.count == 1 ? others[0] : nil
    }

    /// Why the killer is the killer, once the case is solved.
    static func verdict(in alibi: AlibiCase) -> String {
        let room = alibi.floor.rooms[alibi.solution[alibi.victim]]
        return "\(alibi.names[alibi.murderer]) was alone with \(alibi.names[alibi.victim]) \(alibi.floor.roomPhrase(room))."
    }
}

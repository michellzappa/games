import SwiftUI

/// What VoiceOver says for one cell of the plan, on both boards: where it
/// is, the room, the furniture and whether it blocks, a window, who stands
/// there, a cross, and the hint.
extension AlibiGame {
    func accessibilityLabel(cell: Int) -> String {
        let floor = alibi.floor
        var parts = ["Row \(floor.row(cell) + 1), column \(floor.column(cell) + 1)", floor.roomNames[floor.rooms[cell]]]
        if let kind = floor.furniture[cell] {
            parts.append(kind.blocks ? "\(kind.name), nobody stands here" : kind.name)
        }
        if floor.furniture[cell]?.blocks != true, unavailableCells.contains(cell: cell) {
            parts.append("blocked by another person's row or column")
        }
        if floor.windows.contains(cell: cell) { parts.append("by a window") }
        if let person = occupant(of: cell) {
            var who = person == alibi.victim ? "\(alibi.names[person]), the victim, lies here" : "\(alibi.names[person]) stands here"
            if houseRulePeople.contains(person) { who += ", sharing a row or column" }
            if cluePeople.contains(person) { who += ", breaking a clue" }
            if selected == person { who += ", picked up" }
            parts.append(who)
        } else if crosses.contains(cell: cell) {
            parts.append("crossed out")
        }
        if hint?.showsCell == true, hint?.cell == cell { parts.append("the hinted cell") }
        return parts.joined(separator: ", ") + "."
    }

    var accessibilityHintText: String {
        selected.map { "Double-tap to put \(alibi.names[$0]) here." } ?? "Double-tap to cross out, or to pick up the person here."
    }
}

/// One invisible cell over the pixel board, so VoiceOver can read and use
/// the plan cell by cell. Taps still go to the grid underneath.
struct AlibiAccessibleCell: View {
    let game: AlibiGame
    let cell: Int

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(game.accessibilityLabel(cell: cell))
            .accessibilityHint(game.accessibilityHintText)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { game.tap(cell) }
            .accessibilityAction(named: "Clear") { game.clear(cell) }
    }
}

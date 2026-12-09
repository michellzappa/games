import GameShell
import SwiftUI

/// The pieces of a case that the game screen and the tutorial share: the
/// map, the roster, the status line and the case file.

/// The map: the pixel board when its art is in the bundle and `pixel` is
/// on, else the plain plan.
struct AlibiMap: View {
    let game: AlibiGame
    var pixel = true

    var body: some View {
        Group {
            if pixel && AlibiPixelArt.shared.isAvailable {
                AlibiPixelBoardView(game: game)
            } else {
                AlibiBoardView(game: game)
            }
        }
        .overlay {
            if game.phase == .solved { AlibiCaseClosedStamp() }
        }
    }

    /// The map's height for a width; the plain plan is square.
    static func height(width: CGFloat, size: Int, pixel: Bool) -> CGFloat {
        pixel && AlibiPixelArt.shared.isAvailable ? width * AlibiPixelBoardView.aspect(size: size) : width
    }
}

/// One slot per person, every slot the same square, sized so the whole
/// roster fits one row. A person waits in their slot until they go on the
/// map; then the slot is empty, so nobody is ever shown twice. Every slot
/// is also a tab: tapping it opens that person's case file below.
struct AlibiRoster: View {
    let game: AlibiGame
    let width: CGFloat
    var pixel = true
    var maxSide: CGFloat = 60

    private var alibi: AlibiCase { game.alibi }

    var body: some View {
        let spacing: CGFloat = 6
        let count = CGFloat(alibi.people)
        let side = max(28, min(maxSide, ((width - spacing * (count - 1)) / count).rounded(.down)))
        HStack(spacing: spacing) {
            ForEach(0..<alibi.people, id: \.self) { person in
                slot(person, side: side)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func slot(_ person: Int, side: CGFloat) -> some View {
        let waiting = game.placement[person] == nil
        let selected = waiting && game.selected == person
        let hinted = game.hint?.person == person
        let reading = game.reading == person
        let slotShape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return Button {
            game.select(person)
        } label: {
            ZStack {
                slotShape
                    .fill(selected ? GameAccent.third.color.opacity(0.45) : Color.primary.opacity(waiting ? 0.06 : 0.02))
                slotShape
                    .strokeBorder(
                        hinted || reading ? GameAccent.third.color : AlibiInk.color.opacity(waiting ? 0.35 : 0.14),
                        style: StrokeStyle(lineWidth: hinted || selected || reading ? 2 : 1.25, dash: waiting ? [] : [3, 3])
                    )
                // A placed person leaves a faint shadow, so the roster keeps its order.
                PersonGlyph(alibi: alibi, person: person, size: side * 0.84, pixel: pixel)
                    .offset(y: selected ? -4 : 0)
                    .opacity(waiting ? 1 : 0.2)
            }
            .frame(width: side, height: side)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(waiting ? alibi.names[person] : "\(alibi.names[person]), on the map")
        .accessibilityHint(waiting ? "Opens their clues and picks them up. Then tap a cell on the map." : "Opens their clues and picks them up from the map.")
        .accessibilityAddTraits(selected || reading ? .isSelected : [])
    }
}

/// The hint, a broken rule, or what to do next, in that order.
struct AlibiStatusLine: View {
    let game: AlibiGame
    var noHint = false

    var body: some View {
        let alibi = game.alibi
        var text: String
        var color: Color = .secondary
        if let hint = game.hint {
            text = hint.showsCell ? hint.text : hint.text + " Tap the bulb again to see where."
            color = .primary
        } else if let refusal = game.refusal {
            text = refusal
            color = GameAccent.danger.color
        } else if game.houseRuleText != nil || game.clueText != nil {
            return AnyView(VStack(alignment: .leading, spacing: 4) {
                if let line = game.houseRuleText { ruleLine("Row or column", line, GameAccent.third.color) }
                if let line = game.clueText { ruleLine("Clue broken", line, GameAccent.danger.color) }
            }
            .frame(maxWidth: .infinity, alignment: .leading))
        } else if noHint {
            text = "No hint left to give."
        } else if let person = game.selected {
            text = "Tap a cell to put \(alibi.names[person]) there."
        } else {
            text = "Tap someone in the roster to read their clues, then tap a cell to place them. Tap an empty cell to cross it out."
        }
        return AnyView(Text(text)
            .font(.footnote)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true))
    }

    /// One broken rule, named by its set: the grid's rows and columns, or
    /// a clue. Each set keeps its colour on the board and here.
    private func ruleLine(_ label: String, _ text: String, _ color: Color) -> some View {
        (Text(label + ". ").fontWeight(.bold) + Text(text))
            .font(.footnote)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The open case file: one person at a time, the one in `game.reading`.
/// The roster above is the tab strip. When the person stands on the map,
/// Back to roster takes them off: removing someone is a choice, never the
/// side effect of a second tap.
struct AlibiCaseFile: View {
    let game: AlibiGame
    var pixel = true

    private var alibi: AlibiCase { game.alibi }

    var body: some View {
        let person = min(game.reading, alibi.people - 1)
        let placed = game.placement[person] != nil
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                PersonGlyph(alibi: alibi, person: person, size: 32, pixel: pixel)
                Text(alibi.names[person])
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .lineLimit(1)
                if person == alibi.victim {
                    Text("VICTIM")
                        .font(.system(.caption2, design: .monospaced, weight: .bold))
                        .foregroundStyle(GameAccent.danger.color)
                }
                Spacer(minLength: 0)
                if placed && game.phase == .placing {
                    Button("Back to roster") { game.remove(person) }
                        .buttonStyle(.game(.quiet, tint: .first, size: .inline))
                }
            }
            let broken = game.brokenClues(of: person)
            ForEach(Array(alibi.clues[person].enumerated()), id: \.offset) { _, clue in
                let isBroken = broken.contains(clue)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(isBroken ? "×" : "·").font(.body.weight(.black))
                    Text(alibi.text(clue, of: person))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(isBroken ? GameAccent.danger.color : Color.primary)
                .accessibilityLabel(isBroken ? "Broken: \(alibi.text(clue, of: person))" : alibi.text(clue, of: person))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.primary.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GameAccent.third.color.opacity(0.65), lineWidth: 1.5))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Case file, \(alibi.names[person])")
    }
}

extension View {
    /// A card surface for panels that float over the game.
    func alibiPanel() -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return self
            .background(shape.fill(Appearance.shared.gameBackground))
            .overlay(shape.strokeBorder(AlibiInk.color.opacity(0.18), lineWidth: 1.25))
            .shadow(color: AlibiInk.color.opacity(0.14), radius: 10, y: 4)
    }
}

/// The one solved moment, in a case and in the tutorial: a rubber stamp
/// that slams onto the map. The map also lights the victim's room from the
/// moment everyone stands (`AlibiScene(game:)`), so the stamp lands on the
/// room that named the killer.
struct AlibiCaseClosedStamp: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        let stampShape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Text("CASE CLOSED")
            .font(.system(size: 28, weight: .black, design: .rounded))
            .tracking(3)
            .foregroundStyle(Color(red: 0.97, green: 0.93, blue: 0.84))
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(stampShape.fill(GameAccent.first.color))
            .overlay(stampShape.strokeBorder(AlibiInk.color.opacity(0.85), lineWidth: 2.5))
            .shadow(color: AlibiInk.color.opacity(0.35), radius: 6, y: 3)
            .rotationEffect(.degrees(-7))
            .scaleEffect(landed || reduceMotion ? 1 : 2.4)
            .opacity(landed || reduceMotion ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.55).delay(0.15)) { landed = true }
            }
            .accessibilityElement()
            .accessibilityLabel("Case closed")
    }
}

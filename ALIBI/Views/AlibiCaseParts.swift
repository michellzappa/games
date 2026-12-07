import GameShell
import SwiftUI

/// The pieces of a case that the game screen and the tutorial share: the
/// map, the roster, the status line, the clue cards and the accusation.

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
        return Button {
            game.select(person)
        } label: {
            ZStack {
                Rectangle()
                    .fill(selected ? GameAccent.third.color.opacity(0.45) : Color.primary.opacity(waiting ? 0.06 : 0.02))
                Rectangle()
                    .strokeBorder(
                        hinted || reading ? GameAccent.third.color : AlibiInk.color.opacity(waiting ? 0.9 : 0.2),
                        style: StrokeStyle(lineWidth: hinted || selected || reading ? 2.5 : 1.5, dash: waiting ? [] : [3, 3])
                    )
                if waiting {
                    PersonGlyph(alibi: alibi, person: person, size: side * 0.84, pixel: pixel)
                        .offset(y: selected ? -4 : 0)
                }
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
        } else if let conflict = game.conflictText {
            text = conflict
            color = GameAccent.danger.color
        } else if noHint {
            text = "No hint left to give."
        } else if let person = game.selected {
            text = "Tap a cell to put \(alibi.names[person]) there."
        } else {
            text = "Tap someone in the roster to read their clues, then tap a cell to place them. Tap an empty cell to cross it out."
        }
        return Text(text)
            .font(.footnote)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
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
                    .font(.system(.headline, design: .monospaced, weight: .bold))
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
            ForEach(Array(alibi.clues[person].enumerated()), id: \.offset) { _, clue in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("·").font(.body.weight(.black))
                    Text(alibi.text(clue, of: person))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Rectangle().fill(Color.primary.opacity(0.06)))
        .overlay(Rectangle().strokeBorder(GameAccent.third.color, lineWidth: 2))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Case file, \(alibi.names[person])")
    }
}

/// Who did it: one button per suspect, and the reason after a wrong name.
struct AlibiAccusePanel: View {
    let game: AlibiGame
    var pixel = true
    var onWrong: () -> Void = {}

    private var alibi: AlibiCase { game.alibi }

    var body: some View {
        VStack(spacing: 14) {
            Text("The murderer is the only other person in \(alibi.names[alibi.victim])'s room.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120))], spacing: 10) {
                ForEach((0..<alibi.people).filter { $0 != alibi.victim }, id: \.self) { suspect in
                    Button {
                        if game.accuse(suspect) {
                            GameAudio.shared.play(.completion)
                        } else {
                            GameAudio.shared.play(.mismatch)
                            onWrong()
                        }
                    } label: {
                        HStack(spacing: 6) {
                            PersonGlyph(alibi: alibi, person: suspect, size: 24, pixel: pixel)
                            Text(alibi.names[suspect])
                        }
                    }
                    .buttonStyle(.game(.secondary, tint: .second, size: .compact))
                }
            }
            if let message = game.accusationMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(GameAccent.danger.color)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

extension View {
    /// A pixel panel: the screen background, a hard ink outline and a hard
    /// drop, for cards that float over the game.
    func alibiPanel() -> some View {
        self
            .background(Rectangle().fill(Appearance.shared.gameBackground))
            .overlay(Rectangle().strokeBorder(AlibiInk.color, lineWidth: 3))
            .background(Rectangle().fill(AlibiInk.color).offset(x: 5, y: 5))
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
        GeometryReader { proxy in
            let pixel = max(2, (proxy.size.width * 0.62 / 66).rounded(.down))
            PixelText(text: "Case closed", pixel: pixel, color: Color(red: 0.97, green: 0.93, blue: 0.84))
                .padding(.horizontal, pixel * 3)
                .padding(.vertical, pixel * 2.5)
                .background(GameAccent.first.color)
                .overlay(Rectangle().strokeBorder(AlibiInk.color, lineWidth: pixel))
                .background(AlibiInk.color.offset(x: pixel * 1.5, y: pixel * 1.5))
                .rotationEffect(.degrees(-7))
                .scaleEffect(landed || reduceMotion ? 1 : 2.4)
                .opacity(landed || reduceMotion ? 1 : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .allowsHitTesting(false)
        .sensoryFeedback(.success, trigger: landed)
        .onAppear {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.55).delay(0.15)) { landed = true }
        }
        .accessibilityElement()
        .accessibilityLabel("Case closed")
    }
}

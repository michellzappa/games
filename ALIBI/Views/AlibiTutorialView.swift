import GameShell
import SwiftUI

/// The guided first play: the goal, the two house rules, one clue read on
/// the plan, the murder, then a 4 by 4 practice case the learner solves
/// and closes. The worked steps share one 5 by 5 case, shown the same size
/// on every step.
struct AlibiTutorialView: View {
    let onFinish: () -> Void

    @State private var step = 0
    @State private var practice = AlibiTutorialView.freshPractice()
    private let demo = AlibiLevel.practice(1, size: 5).makeCase()

    private static let stepCount = 5
    private static let boardWidth: CGFloat = 280

    private static func freshPractice() -> AlibiGame {
        let level = AlibiLevel.practice(2, size: 4)
        return AlibiGame(level: level, alibi: level.makeCase())
    }

    var body: some View {
        TutorialFrame(
            stepCount: Self.stepCount,
            step: $step,
            canAdvance: step != 4 || practice.phase == .solved,
            blockedHint: "Close the case to continue, or use a hint.",
            onFinish: onFinish
        ) {
            VStack(alignment: .leading, spacing: 18) {
                switch step {
                case 0: goalStep
                case 1: rulesStep
                case 2: clueStep
                case 3: murderStep
                default: practiceStep
                }
            }
        } extra: {
            if step == 4 {
                Button("Hint") { _ = practice.requestHint() }
                    .buttonStyle(.game(.secondary, tint: .third, size: .large))
                    .disabled(practice.phase != .placing)
            }
        }
    }

    // MARK: Steps

    private var goalStep: some View {
        Group {
            TutorialText.heading("Who was where?", "Someone in this house was murdered. Everyone else was somewhere on the plan when it happened.")
            board(.solved(demo))
            TutorialText.paragraph("Each person has a few clues. Put every person on the plan so that all their clues are true. The last one in place gives the killer away.")
        }
    }

    private var rulesStep: some View {
        Group {
            TutorialText.heading("Two house rules", "They hold in every case, on top of the clues.")
            TutorialText.ruleRow("square.grid.3x3", "One per row, one per column", "Each row of the plan holds exactly one person. So does each column.")
            TutorialText.ruleRow("xmark.square", "Not on dark furniture", "Nobody stands on a table, a plant, a bookcase, a piano, a stove, a bath or a desk.")
            furnitureRow([.table, .plant, .bookcase, .stove, .desk])
            TutorialText.ruleRow("checkmark.square", "Seats and rugs are fine", "People can stand on chairs, sofas, beds, rugs and benches.")
            furnitureRow([.chair, .sofa, .bed, .rug, .bench])
        }
    }

    private var clueStep: some View {
        let example = firstSimpleClue
        return Group {
            TutorialText.heading("Reading a clue", "A clue rules out every cell where it would be false.")
            board(.solved(demo, people: false, highlight: example?.mask ?? 0))
            if let example {
                TutorialText.paragraph("\(example.text) The lit cells are the only places that clue allows.")
            }
            TutorialText.paragraph("North is the top of the plan and west is the left. Next to means the cell above, below, left or right. Every room has its name at one of its corners.")
        }
    }

    private var murderStep: some View {
        Group {
            TutorialText.heading("The murder", "\(demo.names[demo.victim]) lies where they fell.")
            board(.solved(demo, highlight: demo.floor.roomMasks[demo.floor.rooms[demo.solution[demo.victim]]]))
            TutorialText.paragraph("The victim was alone with the murderer, so their room holds exactly two people. When everyone is placed and no rule breaks, the case closes and the other person in that room is the killer. Here it is \(demo.names[demo.murderer]).")
            TutorialText.paragraph("A red ring under someone means they break a rule where they stand. Crosses are your own notes: tap an empty cell to cross it out.")
        }
    }

    private var practiceStep: some View {
        Group {
            TutorialText.heading("Your turn", "A small house with four people. Pick someone from the roster, then a cell.")
            AlibiMap(game: practice)
                .haptic(practice.haptic)
                .frame(width: Self.boardWidth, height: AlibiMap.height(width: Self.boardWidth, size: practice.alibi.size, pixel: true))
                .frame(maxWidth: .infinity)
                .overlay {
                    if practice.phase == .solved {
                        ConfettiView().allowsHitTesting(false).transition(.opacity)
                    }
                }
            AlibiRoster(game: practice, width: Self.boardWidth, maxSide: 52)
            AlibiCaseFile(game: practice)
            switch practice.phase {
            case .placing:
                AlibiStatusLine(game: practice)
            case .solved:
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(practice.alibi.names[practice.alibi.murderer]) did it.")
                        .font(.system(.headline, design: .monospaced))
                        .foregroundStyle(GameAccent.second.color)
                    Text(AlibiRules.verdict(in: practice.alibi))
                        .font(.subheadline)
                    Text("That is the whole game. Tap Play to open your first house.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Button("New case") {
                let level = AlibiLevel.practice(Int.random(in: 3...999), size: 4)
                practice = AlibiGame(level: level, alibi: level.makeCase())
            }
            .buttonStyle(.game(.quiet, size: .inline))
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Pieces

    /// The first clue about one person alone, with the cells it allows.
    private var firstSimpleClue: (text: String, mask: CellMask)? {
        for (owner, clue) in demo.allClues {
            if let mask = demo.floor.mask(for: clue) {
                return (demo.text(clue, of: owner), mask)
            }
        }
        return nil
    }

    private func board(_ scene: AlibiScene) -> some View {
        AlibiPixelBoardView(scene: scene)
            .frame(width: Self.boardWidth, height: Self.boardWidth * AlibiPixelBoardView.aspect(size: scene.floor.size))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    private func furnitureRow(_ kinds: [Furniture]) -> some View {
        HStack(spacing: 8) {
            ForEach(kinds, id: \.self) { kind in
                if AlibiPixelArt.shared.isAvailable {
                    Image(decorative: AlibiPixelArt.shared.furniture[AlibiPixelArt.index(of: kind)], scale: 1)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 44, height: 44)
                        .background(Color.primary.opacity(0.05))
                        .overlay(Rectangle().strokeBorder(AlibiInk.color.opacity(0.3), lineWidth: 1))
                        .accessibilityLabel(kind.name)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

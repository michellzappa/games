import GameShell
import SwiftUI

/// The guided first play, shown on the plan: the goal, the sudoku rule
/// (animated, people go in and cross out their rows and columns), the
/// furniture, one clue crossing out cells, the rules working together,
/// the murder, then a 4 by 4 practice case the learner solves and closes. The worked steps share one 5 by 5 case, shown the same size
/// on every step.
struct AlibiTutorialView: View {
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = 0
    @State private var practice = AlibiTutorialView.freshPractice()
    private let demo = AlibiLevel.practice(1, size: 5).makeCase()

    private static let stepCount = 7
    private static let boardWidth: CGFloat = 280

    private static func freshPractice() -> AlibiGame {
        let level = AlibiLevel.practice(2, size: 4)
        return AlibiGame(level: level, alibi: level.makeCase())
    }

    var body: some View {
        TutorialFrame(
            stepCount: Self.stepCount,
            step: $step,
            canAdvance: step != 6 || practice.phase == .solved,
            blockedHint: "Close the case to continue, or use a hint.",
            onFinish: onFinish
        ) {
            VStack(alignment: .leading, spacing: 18) {
                switch step {
                case 0: goalStep
                case 1: rowsStep
                case 2: furnitureStep
                case 3: clueStep
                case 4: logicStep
                case 5: murderStep
                default: practiceStep
                }
            }
        } extra: {
            if step == 6 {
                Button("Hint") { _ = practice.requestHint() }
                    .buttonStyle(.game(.secondary, tint: .third, size: .large))
                    .disabled(practice.phase != .placing)
            }
        }
    }

    // MARK: Steps

    private var goalStep: some View {
        Group {
            TutorialText.heading("Who was where?", "Someone in this house was murdered. Your job is to put everyone back where they stood.")
            board(.solved(demo))
            TutorialText.paragraph("Each person has a few clues. Place everyone so that every clue is true. The last one in place gives the killer away.")
        }
    }

    /// The sudoku rule, shown: people go in one by one, and each one
    /// crosses out their row and their column.
    private var rowsStep: some View {
        Group {
            TutorialText.heading("One per row, one per column", "Like a sudoku. Every row holds exactly one person, and so does every column.")
            animated(frames: demo.people + 2) { frame in
                let placed = Array(0..<min(frame, demo.people))
                return scene(placed: placed, crosses: lines(through: placed))
            }
            TutorialText.paragraph("Each person you place rules out their whole row and their whole column. Watch the crosses spread until only one cell is left for the last person.")
        }
    }

    private var furnitureStep: some View {
        let blocked = (0..<demo.floor.cellCount).reduce(CellMask(0)) { mask, cell in
            demo.floor.furniture[cell]?.blocks == true ? mask | .cell(cell) : mask
        }
        let seats = (0..<demo.floor.cellCount).reduce(CellMask(0)) { mask, cell in
            demo.floor.furniture[cell].map { !$0.blocks } == true ? mask | .cell(cell) : mask
        }
        return Group {
            TutorialText.heading("Furniture", "Some furniture fills its cell. Some you can stand on.")
            board(AlibiScene(floor: demo.floor, crosses: blocked, highlight: seats, quiet: true))
            TutorialText.ruleRow("xmark.square", "Crossed: nobody stands here", "Tables, plants, bookcases, pianos, stoves, baths and desks fill their cell.")
            furnitureRow([.table, .plant, .bookcase, .stove, .desk])
            TutorialText.ruleRow("checkmark.square", "Lit: fine to stand on", "Chairs, sofas, beds, rugs and benches. A clue can say someone sat there.")
            furnitureRow([.chair, .sofa, .bed, .rug, .bench])
        }
    }

    private var clueStep: some View {
        let example = firstSimpleClue
        return Group {
            TutorialText.heading("Reading a clue", "A clue rules out every cell where it would be false.")
            if let example {
                TutorialText.paragraph("\(example.text)")
                animated(frames: 3) { frame in
                    let others = demo.floor.standable & ~example.mask
                    return AlibiScene(floor: demo.floor, crosses: frame >= 1 ? others : 0, highlight: frame >= 2 ? example.mask : 0, quiet: true)
                }
                TutorialText.paragraph("Cross out every cell where the clue is false. The lit cells are all that is left for that person.")
            }
            TutorialText.paragraph("North is the top of the plan and west is the left. Next to means the cell above, below, left or right.")
        }
    }

    /// Two rules together leave one cell: everyone else's rows and columns
    /// cross out most of the plan, the clue crosses out more, and one cell
    /// is left.
    private var logicStep: some View {
        let example = firstSimpleClue
        let owner = example?.owner ?? 0
        let others = (0..<demo.people).filter { $0 != owner }
        return Group {
            TutorialText.heading("Put it together", "The rows, the furniture and the clues work on the same plan.")
            animated(frames: 4) { frame in
                var crosses = lines(through: others)
                if frame >= 1, let example { crosses |= demo.floor.standable & ~example.mask }
                let placed = frame >= 3 ? others + [owner] : others
                return scene(placed: placed, crosses: crosses & ~(frame >= 3 ? CellMask.cell(demo.solution[owner]) : 0),
                             highlight: frame == 2 ? .cell(demo.solution[owner]) : 0)
            }
            TutorialText.paragraph("With everyone else in place, one row and one column are still open. They meet in one cell, and \(demo.names[owner])'s clue allows it, so that is where \(demo.names[owner]) stood.")
            TutorialText.paragraph("Every case works like this. You never have to guess.")
        }
    }

    private var murderStep: some View {
        Group {
            TutorialText.heading("The murder", "\(demo.names[demo.victim]) lies where they fell.")
            board({
                var scene = AlibiScene.solved(demo, highlight: demo.floor.roomMasks[demo.floor.rooms[demo.solution[demo.victim]]])
                scene.spotlight = true
                return scene
            }())
            TutorialText.paragraph("The victim was alone with the murderer, so their room holds exactly two people. When everyone is placed and no rule breaks, the case closes and the other person in that room is the killer. Here it is \(demo.names[demo.murderer]).")
            TutorialText.paragraph("A brass ring and a dashed line mean two people share a row or column. A red ring means someone breaks one of their clues. Crosses are your own notes: tap an empty cell to cross it out.")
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
    private var firstSimpleClue: (owner: Int, text: String, mask: CellMask)? {
        for (owner, clue) in demo.allClues where owner != demo.victim {
            if let mask = demo.floor.mask(for: clue) {
                return (owner, demo.text(clue, of: owner), mask)
            }
        }
        return nil
    }

    /// The demo case with `placed` people at their answer cells.
    private func scene(placed: [Int], crosses: CellMask, highlight: CellMask = 0) -> AlibiScene {
        let figures = placed.map { person in
            AlibiScene.Figure(
                cell: demo.solution[person],
                sprite: person == demo.victim ? AlibiPixelArt.lying : AlibiPixelArt.sprite(for: demo.names[person]),
                lying: person == demo.victim
            )
        }
        return AlibiScene(floor: demo.floor, figures: figures, crosses: crosses, highlight: highlight, quiet: true)
    }

    /// Every empty cell in the rows and columns of the placed people.
    private func lines(through placed: [Int]) -> CellMask {
        let floor = demo.floor
        var mask: CellMask = 0
        for person in placed {
            let cell = demo.solution[person]
            mask |= floor.rowMasks[cell / floor.size] | floor.columnMasks[cell % floor.size]
        }
        for person in placed { mask &= ~CellMask.cell(demo.solution[person]) }
        return mask & floor.standable
    }

    /// A board that steps through `frames` scenes, one a second, then
    /// starts again. With Reduce Motion on it shows the last frame.
    private func animated(frames: Int, _ make: @escaping (Int) -> AlibiScene) -> some View {
        TimelineView(.periodic(from: .now, by: 1.1)) { context in
            let tick = Int(context.date.timeIntervalSinceReferenceDate / 1.1)
            board(make(reduceMotion ? frames - 1 : tick % (frames + 1) == frames ? frames - 1 : tick % (frames + 1)))
        }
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
                    let previewShape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                    Image(decorative: AlibiPixelArt.shared.furniture[AlibiPixelArt.index(of: kind)], scale: 1)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 44, height: 44)
                        .background(previewShape.fill(Color.primary.opacity(0.05)))
                        .overlay(previewShape.strokeBorder(AlibiInk.color.opacity(0.25), lineWidth: 1))
                        .accessibilityLabel(kind.name)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

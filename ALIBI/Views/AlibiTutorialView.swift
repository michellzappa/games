import GameShell
import SwiftUI

/// The guided first play. Every concept is a numbered rule with its own
/// picture on the plan, most of them animated: the case, one per row and
/// column, furniture, clues about places, clues about people, the rules
/// together, the murder, the marks on the board, then the help level the
/// player wants, and a 4 by 4 practice case they solve and close. The
/// worked steps share one 5 by 5 case, shown the same size on every step
/// (MZ, 2026-12-09: "illustrate every concept as a rule").
struct AlibiTutorialView: View {
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AlibiHelpLevel.storageKey) private var helpLevelRaw = AlibiHelpLevel.standard.rawValue
    @State private var step = 0
    @State private var practice = AlibiTutorialView.freshPractice()
    private let demo = AlibiLevel.practice(1, size: 5).makeCase()

    private static let stepCount = 10
    private static let practiceStep = 9
    private static let boardWidth: CGFloat = 280
    private static let miniWidth: CGFloat = 112

    private static func freshPractice() -> AlibiGame {
        let level = AlibiLevel.practice(2, size: 4)
        return AlibiGame(level: level, alibi: level.makeCase(), helpLevel: .current)
    }

    private var helpLevel: AlibiHelpLevel { AlibiHelpLevel(rawValue: helpLevelRaw) ?? .standard }

    var body: some View {
        TutorialFrame(
            stepCount: Self.stepCount,
            step: $step,
            canAdvance: step != Self.practiceStep || practice.phase == .solved,
            blockedHint: "Close the case to continue, or use a hint.",
            onFinish: onFinish
        ) {
            VStack(alignment: .leading, spacing: 18) {
                switch step {
                case 0: caseStep
                case 1: rowsStep
                case 2: furnitureStep
                case 3: placeCluesStep
                case 4: peopleCluesStep
                case 5: logicStep
                case 6: murderStep
                case 7: marksStep
                case 8: helpStep
                default: practiceStep
                }
            }
        } extra: {
            if step == Self.practiceStep {
                Button("Hint") { _ = practice.requestHint() }
                    .buttonStyle(.game(.secondary, tint: .third, size: .large))
                    .disabled(practice.phase != .placing)
            }
        }
    }

    // MARK: Steps

    private var caseStep: some View {
        Group {
            badge("THE CASE")
            TutorialText.heading("Who was where?", "Someone in this house was murdered. Put everyone back where they stood.")
            board(.solved(demo))
            lineup
            TutorialText.paragraph("Each suspect has a few clues. Place everyone so that every clue is true. The last one in place gives the killer away.")
        }
    }

    /// The sudoku rule, shown: people go in one by one, and each one
    /// crosses out their row and their column.
    private var rowsStep: some View {
        Group {
            badge("RULE 1")
            TutorialText.heading("One per row, one per column", "Like a sudoku. Every row holds exactly one person, and so does every column.")
            animated(frames: demo.people + 2) { frame in
                let placed = Array(0..<min(frame, demo.people))
                return scene(placed: placed, crosses: lines(through: placed))
            }
            TutorialText.paragraph("Each person you place rules out their whole row and their whole column. Watch the crosses spread until one cell is left for the last person.")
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
            badge("RULE 2")
            TutorialText.heading("Furniture", "Some furniture fills its cell. Some you can stand on.")
            animated(frames: 3) { frame in
                AlibiScene(floor: demo.floor, crosses: frame >= 1 ? blocked : 0, highlight: frame >= 2 ? seats : 0, quiet: true)
            }
            furnitureRow([.table, .plant, .bookcase, .stove, .desk], blocks: true)
            TutorialText.ruleRow("xmark.square", "Nobody stands here", "Tables, plants, bookcases, pianos, stoves, baths and desks fill their cell.")
            furnitureRow([.chair, .sofa, .bed, .rug, .bench], blocks: false)
            TutorialText.ruleRow("checkmark.square", "Fine to stand on", "Chairs, sofas, beds, rugs and benches. A clue can say someone sat there.")
        }
    }

    /// Every kind of clue about a place, one after another: the clue as
    /// the case file shows it, then the cells it rules out, then the cells
    /// it leaves.
    private var placeCluesStep: some View {
        let examples = placeClues
        return Group {
            badge("RULE 3")
            TutorialText.heading("Clues about places", "A clue rules out every cell where it would be false.")
            cycling(examples.count, frames: 3) { index, frame in
                let example = examples[index]
                return (
                    example.owner,
                    example.text,
                    AlibiScene(floor: demo.floor, crosses: frame >= 1 ? demo.floor.standable & ~example.mask : 0,
                               highlight: frame >= 2 ? example.mask : 0, quiet: true)
                )
            }
            TutorialText.paragraph("A room, a piece of furniture, a window, a corner. Cross out where the clue is false; the lit cells are all that is left for that person. North is the top of the plan, and next to means the cell above, below, left or right.")
        }
    }

    /// Every kind of clue about other people: the partner stands at their
    /// cell, and the lit cells are where the clue lets its owner be.
    private var peopleCluesStep: some View {
        let examples = peopleClues
        return Group {
            badge("RULE 4")
            TutorialText.heading("Clues about people", "Some clues place a person against someone else.")
            cycling(examples.count, frames: 3) { index, frame in
                let example = examples[index]
                let partners = example.partners.map { person in
                    AlibiScene.Figure(cell: demo.solution[person], sprite: sprite(person), lying: person == demo.victim)
                }
                var scene = AlibiScene(floor: demo.floor, crosses: frame >= 1 ? demo.floor.standable & ~example.mask & ~example.partnerCells : 0,
                                       highlight: frame >= 2 ? example.mask : 0, quiet: true)
                scene.figures = partners
                return (example.owner, example.text, scene)
            }
            TutorialText.paragraph("Further north or west, diagonally next to, the same room or a different one, alone or with company. Once the other person stands, the clue works like a place.")
        }
    }

    /// Two rules together leave one cell: everyone else's rows and columns
    /// cross out most of the plan, the clue crosses out more, and one cell
    /// is left.
    private var logicStep: some View {
        let example = placeClues.first
        let owner = example?.owner ?? 0
        let others = (0..<demo.people).filter { $0 != owner }
        return Group {
            badge("RULE 5")
            TutorialText.heading("Put it together", "Rows, furniture and clues work on the same plan.")
            if let example { clueCard(owner: owner, text: example.text) }
            animated(frames: 4) { frame in
                var crosses = lines(through: others)
                if frame >= 1, let example { crosses |= demo.floor.standable & ~example.mask }
                let placed = frame >= 3 ? others + [owner] : others
                return scene(placed: placed, crosses: crosses & ~(frame >= 3 ? CellMask.cell(demo.solution[owner]) : 0),
                             highlight: frame == 2 ? .cell(demo.solution[owner]) : 0)
            }
            TutorialText.paragraph("With everyone else in place, one row and one column are still open. They meet in one cell, and \(demo.names[owner])'s clue allows it, so that is where \(demo.names[owner]) stood. Every case works like this. You never have to guess.")
        }
    }

    private var murderStep: some View {
        Group {
            badge("RULE 6")
            TutorialText.heading("The murder", "\(demo.names[demo.victim]) was alone with the killer.")
            TimelineView(.periodic(from: .now, by: 1.1)) { context in
                let lit = reduceMotion || Int(context.date.timeIntervalSinceReferenceDate / 1.1) % 4 >= 1
                ZStack {
                    board({
                        var scene = AlibiScene.solved(demo, highlight: lit ? victimRoom : 0)
                        scene.spotlight = lit
                        return scene
                    }())
                    if lit { AlibiCaseClosedStamp() }
                }
            }
            TutorialText.paragraph("The victim's room holds exactly two people. When everyone is placed and no rule breaks, the case closes, and the other person in that room is the killer. Here it is \(demo.names[demo.murderer]).")
        }
    }

    /// What the board shows while you play, one picture per mark.
    private var marksStep: some View {
        Group {
            badge("THE MARKS")
            TutorialText.heading("Reading the board", "The board tells you when something is wrong.")
            markRow(sharedLineScene, "A brass ring", "Two people share a row or a column. The dashed line shows which.")
            markRow(brokenClueScene, "A red ring", "This person breaks one of their own clues, or the murder rule.")
            markRow(crossesScene, "Crosses", "Your own notes. Tap an empty cell to cross it out, tap again to clear it.")
        }
    }

    /// The player picks how much the board helps. The practice case and
    /// every case after it use the choice; Settings changes it later.
    private var helpStep: some View {
        Group {
            badge("YOUR CALL")
            TutorialText.heading("How much help?", "Pick how much the board checks for you. You can change it in Settings.")
            ForEach(AlibiHelpLevel.allCases) { level in
                Button {
                    helpLevelRaw = level.rawValue
                    practice.helpLevel = level
                } label: {
                    HStack(spacing: 12) {
                        mini(helpScene(level))
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(level.title).font(.headline)
                                if level == .standard {
                                    Text("Suggested").font(.caption.weight(.semibold)).opacity(0.7)
                                }
                            }
                            Text(level.summary)
                                .font(.footnote)
                                .multilineTextAlignment(.leading)
                                .opacity(0.85)
                        }
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.game(level == helpLevel ? .primary : .secondary, tint: .second, size: .large))
                .accessibilityLabel("\(level.title). \(level.summary)")
                .accessibilityAddTraits(level == helpLevel ? .isSelected : [])
            }
        }
    }

    private var practiceStep: some View {
        Group {
            badge("YOUR TURN")
            TutorialText.heading("Close a case", "A small house with four people. Pick someone from the roster, then a cell.")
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
                practice = AlibiGame(level: level, alibi: level.makeCase(), helpLevel: helpLevel)
            }
            .buttonStyle(.game(.quiet, size: .inline))
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: Examples

    private typealias Example = (owner: Int, text: String, mask: CellMask)

    /// One clue of every place kind the demo house allows, each about a
    /// suspect it holds true for.
    private var placeClues: [Example] {
        let floor = demo.floor
        let suspects = (0..<demo.people).filter { $0 != demo.victim }
        var kinds: [Clue] = []
        if let room = floor.rooms.first { kinds.append(.inRoom(room)) }
        if let room = floor.rooms.last { kinds.append(.notInRoom(room)) }
        let present = Set(floor.furniture.compactMap { $0 })
        if let blocker = Furniture.allCases.first(where: { $0.blocks && present.contains($0) }) { kinds.append(.besideFurniture(blocker)) }
        if let seat = Furniture.allCases.first(where: { !$0.blocks && present.contains($0) }) { kinds.append(.onFurniture(seat)) }
        kinds.append(.byWindow)
        kinds.append(.inCorner)
        return kinds.compactMap { clue in
            guard let mask = floor.mask(for: clue), mask & floor.standable != 0,
                  let owner = suspects.first(where: { mask & .cell(demo.solution[$0]) != 0 }) ?? suspects.first
            else { return nil }
            return (owner, demo.text(clue, of: owner), mask & floor.standable)
        }
    }

    private typealias PeopleExample = (owner: Int, text: String, mask: CellMask, partners: [Int], partnerCells: CellMask)

    /// One clue of every people kind, true in the demo's answer: the
    /// partner stands at their cell and the mask is every cell the clue
    /// leaves its owner.
    private var peopleClues: [PeopleExample] {
        let floor = demo.floor
        let suspects = (0..<demo.people).filter { $0 != demo.victim }
        var result: [PeopleExample] = []
        let pairKinds: [(Int) -> Clue] = [{ .northOf($0) }, { .westOf($0) }, { .diagonalTo($0) }, { .sameRoom($0) }, { .otherRoom($0) }]
        for make in pairKinds {
            outer: for owner in suspects {
                for partner in 0..<demo.people where partner != owner {
                    let clue = make(partner)
                    let a = demo.solution[owner], b = demo.solution[partner]
                    guard clue.pairHolds(a, b, on: floor) else { continue }
                    let mask = floor.standable.cells.reduce(CellMask(0)) { mask, cell in
                        cell != b && clue.pairHolds(cell, b, on: floor) ? mask | .cell(cell) : mask
                    }
                    result.append((owner, demo.text(clue, of: owner), mask, [partner], .cell(b)))
                    break outer
                }
            }
        }
        // A count clue: everyone else stands, and the owner's room is lit.
        if let owner = suspects.first {
            let room = floor.rooms[demo.solution[owner]]
            let others = (0..<demo.people).filter { $0 != owner }
            let company = others.filter { floor.rooms[demo.solution[$0]] == room }.count
            let clue: Clue = company == 0 ? .alone : .inCompany(company)
            let cells = others.reduce(CellMask(0)) { $0 | .cell(demo.solution[$1]) }
            result.append((owner, demo.text(clue, of: owner), floor.roomMasks[room] & floor.standable & ~cells, others, cells))
        }
        return result
    }

    private var victimRoom: CellMask {
        demo.floor.roomMasks[demo.floor.rooms[demo.solution[demo.victim]]]
    }

    // MARK: Mark pictures

    /// Two standable cells in one row, the first row that has two.
    private var sharedPair: (Int, Int, Int)? {
        let floor = demo.floor
        for row in 0..<floor.size {
            let cells = (floor.rowMasks[row] & floor.standable).cells
            if cells.count >= 2 { return (cells[0], cells[cells.count - 1], row) }
        }
        return nil
    }

    private var sharedLineScene: AlibiScene {
        var scene = AlibiScene(floor: demo.floor, quiet: true, labels: false)
        if let (a, b, row) = sharedPair {
            scene.figures = [
                .init(cell: a, sprite: sprite(0), sharesLine: true),
                .init(cell: b, sprite: sprite(1), sharesLine: true),
            ]
            scene.sharedLines = demo.floor.rowMasks[row]
        }
        return scene
    }

    /// A suspect standing somewhere a place clue rules out.
    private var brokenClueScene: AlibiScene {
        var scene = AlibiScene(floor: demo.floor, quiet: true, labels: false)
        if let example = placeClues.first,
           let wrong = (demo.floor.standable & ~example.mask).cells.first {
            scene.figures = [.init(cell: wrong, sprite: sprite(example.owner), isWrong: true)]
            scene.highlight = example.mask
        }
        return scene
    }

    private var crossesScene: AlibiScene {
        let crosses = demo.floor.standable.cells.enumerated().reduce(CellMask(0)) { mask, item in
            item.offset % 3 == 0 ? mask | .cell(item.element) : mask
        }
        return AlibiScene(floor: demo.floor, crosses: crosses, quiet: true, labels: false)
    }

    /// The same moment under each help level: one person in hand and two
    /// placed, one of them breaking a clue.
    private func helpScene(_ level: AlibiHelpLevel) -> AlibiScene {
        var scene = brokenClueScene
        if !level.checksCluesLive {
            scene.figures = scene.figures.map { var figure = $0; figure.isWrong = false; return figure }
            scene.highlight = 0
        }
        if level.shadesBlockedCells, let figure = scene.figures.first {
            let floor = demo.floor
            scene.unavailable = (floor.rowMasks[floor.row(figure.cell)] | floor.columnMasks[floor.column(figure.cell)]) & floor.standable & ~CellMask.cell(figure.cell)
        }
        return scene
    }

    // MARK: Pieces

    private func sprite(_ person: Int) -> Int {
        person == demo.victim ? AlibiPixelArt.lying : AlibiPixelArt.sprite(for: demo.names[person])
    }

    /// A small rubber-stamp label in the pixel font: the rule's number.
    private func badge(_ text: String) -> some View {
        PixelText(text: text, pixel: 2.5, color: GameAccent.third.color)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(AlibiInk.color.opacity(0.85)))
    }

    /// Everyone in the case, the victim last, with their names.
    private var lineup: some View {
        let order = (0..<demo.people).filter { $0 != demo.victim } + [demo.victim]
        return HStack(alignment: .top, spacing: 6) {
            ForEach(order, id: \.self) { person in
                VStack(spacing: 2) {
                    PersonGlyph(alibi: demo, person: person, size: 40)
                    Text(person == demo.victim ? "Victim" : demo.names[person])
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(person == demo.victim ? GameAccent.first.color : .secondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// A clue as the case file shows it: the suspect and the sentence.
    private func clueCard(owner: Int, text: String) -> some View {
        HStack(spacing: 10) {
            PersonGlyph(alibi: demo, person: owner, size: 36)
            Text(text)
                .font(.system(.subheadline, design: .serif))
                .italic()
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .alibiPanel()
    }

    /// Steps through `count` examples, `frames` frames each: a clue card
    /// above a board that shows what the clue does.
    private func cycling(_ count: Int, frames: Int, _ make: @escaping (Int, Int) -> (Int, String, AlibiScene)) -> some View {
        TimelineView(.periodic(from: .now, by: 1.1)) { context in
            let tick = Int(context.date.timeIntervalSinceReferenceDate / 1.1)
            let span = frames + 1
            let index = count == 0 ? 0 : (tick / span) % count
            let frame = reduceMotion ? frames - 1 : min(tick % span, frames - 1)
            if count > 0 {
                let (owner, text, scene) = make(index, frame)
                VStack(spacing: 12) {
                    clueCard(owner: owner, text: text)
                        .id(index)
                        .transition(.opacity)
                    board(scene)
                    dots(count, current: index)
                }
                .animation(.easeInOut(duration: 0.25), value: index)
            }
        }
    }

    private func dots(_ count: Int, current: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Rectangle()
                    .fill(index == current ? GameAccent.third.color : AlibiInk.color.opacity(0.2))
                    .frame(width: 6, height: 6)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityHidden(true)
    }

    private func markRow(_ scene: AlibiScene, _ title: String, _ text: String) -> some View {
        HStack(alignment: .center, spacing: 14) {
            mini(scene)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .alibiPanel()
        .accessibilityElement(children: .combine)
    }

    private func mini(_ scene: AlibiScene) -> some View {
        AlibiPixelBoardView(scene: scene)
            .frame(width: Self.miniWidth, height: Self.miniWidth * AlibiPixelBoardView.aspect(size: scene.floor.size))
            .accessibilityHidden(true)
    }

    /// The demo case with `placed` people at their answer cells.
    private func scene(placed: [Int], crosses: CellMask, highlight: CellMask = 0) -> AlibiScene {
        let figures = placed.map { person in
            AlibiScene.Figure(cell: demo.solution[person], sprite: sprite(person), lying: person == demo.victim)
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
    /// holds the last a beat before starting again. With Reduce Motion on
    /// it shows the last frame.
    private func animated(frames: Int, _ make: @escaping (Int) -> AlibiScene) -> some View {
        TimelineView(.periodic(from: .now, by: 1.1)) { context in
            let tick = Int(context.date.timeIntervalSinceReferenceDate / 1.1)
            board(make(reduceMotion ? frames - 1 : min(tick % (frames + 1), frames - 1)))
        }
    }

    private func board(_ scene: AlibiScene) -> some View {
        AlibiPixelBoardView(scene: scene)
            .frame(width: Self.boardWidth, height: Self.boardWidth * AlibiPixelBoardView.aspect(size: scene.floor.size))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    /// Furniture tiles, each with a small cross or tick: blocks or not.
    private func furnitureRow(_ kinds: [Furniture], blocks: Bool) -> some View {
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
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: blocks ? "xmark" : "checkmark")
                                .font(.system(size: 9, weight: .black))
                                .foregroundStyle(.white)
                                .frame(width: 16, height: 16)
                                .background(Circle().fill(blocks ? GameAccent.first.color : GameAccent.second.color))
                                .offset(x: 4, y: 4)
                        }
                        .accessibilityLabel(kind.name)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}

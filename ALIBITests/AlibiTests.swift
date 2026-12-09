import GameShell
import XCTest
@testable import ALIBI

/// The case rules, the solver and the generator. Every case is seeded, so
/// a failure reproduces exactly.
final class AlibiTests: XCTestCase {
    /// A 4 by 4 house: four 2 by 2 rooms, a table at the top left.
    private func smallCase(clues: [[Clue]], victim: Int = 0, solution: [Int] = [1, 7, 8, 14]) -> AlibiCase {
        let rooms = [0, 0, 1, 1,
                     0, 0, 1, 1,
                     2, 2, 3, 3,
                     2, 2, 3, 3]
        var furniture = [Furniture?](repeating: nil, count: 16)
        furniture[0] = .table
        furniture[5] = .chair
        let floor = Floor(size: 4, rooms: rooms, furniture: furniture, windows: .cell(3),
                          roomNames: ["Kitchen", "Study", "Hall", "Porch"],
                          roomPrepositions: ["in", "in", "in", "on"])
        return AlibiCase(floor: floor, names: ["Ada", "Bram", "Cleo", "Dev"], victim: victim, clues: clues, solution: solution)
    }

    func testConflictsNameTheBrokenRule() {
        let alibi = smallCase(clues: [[.inRoom(0)], [.byWindow], [], []])
        // Ada on the table, Bram in Ada's row, away from the window.
        let conflicts = AlibiRules.conflicts(in: alibi, placement: [0, 2, nil, nil])
        XCTAssertTrue(conflicts.contains(.init(person: 0, kind: .blocked(.table))))
        XCTAssertTrue(conflicts.contains(.init(person: 0, kind: .sharedRow(1))))
        XCTAssertTrue(conflicts.contains(.init(person: 1, kind: .clue(.byWindow))))
    }

    func testMurderRuleNeedsExactlyTwoInTheVictimsRoom() {
        let alibi = smallCase(clues: [[], [], [], []])
        // Ada (victim) and Bram both in the kitchen, the rest elsewhere.
        XCTAssertTrue(AlibiRules.conflicts(in: alibi, placement: [1, 4, 11, 14]).isEmpty)
        XCTAssertEqual(AlibiRules.accused(in: alibi, placement: [1, 4, 11, 14]), 1)
        // Nobody with the victim.
        XCTAssertTrue(AlibiRules.conflicts(in: alibi, placement: [1, 7, 8, 14]).contains(.init(person: 0, kind: .murderRule)))
    }

    func testEveryRoomGetsOneLabelInsideIt() {
        for pack in AlibiPack.all {
            let floor = AlibiLevel.pack(pack, index: 0).makeCase().floor
            let anchors = floor.labelAnchors()
            XCTAssertEqual(anchors.map(\.room), Array(0..<floor.roomCount))
            for anchor in anchors {
                for step in 0..<anchor.width {
                    XCTAssertEqual(floor.rooms[anchor.cell + step], anchor.room, "\(pack) room \(anchor.room)")
                }
            }
        }
    }

    func testRoomPhraseUsesThePreposition() {
        let alibi = smallCase(clues: [[.inRoom(3)], [], [], []])
        XCTAssertEqual(alibi.text(.inRoom(3), of: 0), "Ada was on the porch.")
    }

    func testLastInLinePlacesTheOnlyCandidate() {
        // Only Bram may stand in the two right-hand columns: the others are kept out.
        let alibi = smallCase(clues: [[.inRoom(0)], [], [.inRoom(2)], [.notInRoom(1), .notInRoom(3)]])
        let solver = AlibiSolver(alibi)
        var domains = solver.start
        while let step = solver.deduce(domains, maxTier: 1), step.rule == .clueFilter {
            solver.apply(step, to: &domains)
        }
        let step = solver.deduce(domains, maxTier: 1)
        XCTAssertEqual(step?.rule, .lastInLine)
        XCTAssertEqual(step?.subject, 1)
    }

    func testGeneratedCasesSolveToOneAnswer() {
        for pack in AlibiPack.all {
            let count = pack.isRanked ? (pack.size == .large ? 3 : 6) : (pack.size == .large ? 1 : 2)
            for index in 0..<count {
                let alibi = AlibiLevel.pack(pack, index: index).makeCase()
                let solver = AlibiSolver(alibi)
                let report = solver.solve(maxTier: pack.spec.maxTier)
                XCTAssertTrue(report.solved, "\(pack) \(index) does not solve")
                XCTAssertEqual(report.domains.map(\.trailingZeroBitCount), alibi.solution, "\(pack) \(index)")
                XCTAssertEqual(solver.countSolutions(limit: 2), 1, "\(pack) \(index) is not unique")
                XCTAssertTrue(AlibiRules.conflicts(in: alibi, placement: alibi.solution).isEmpty)
                XCTAssertEqual(AlibiRules.accused(in: alibi, placement: alibi.solution), alibi.murderer)
                XCTAssertTrue(alibi.clues.allSatisfy { (1...AlibiGenerator.maxCluesPerPerson).contains($0.count) })
            }
        }
    }

    func testALevelIsASeed() {
        XCTAssertEqual(AlibiLevel.pack(.manor, index: 4).makeCase(), AlibiLevel.pack(.manor, index: 4).makeCase())
        XCTAssertNotEqual(AlibiLevel.pack(.manor, index: 4).makeCase(), AlibiLevel.pack(.manor, index: 5).makeCase())
    }

    /// The tutorial's worked case and practice case solve to one answer by
    /// direct steps alone, and the worked case has a one-person clue to show.
    func testTutorialCasesAreSmallAndDirect() {
        for (n, size) in [(1, 5), (2, 4)] {
            let alibi = AlibiLevel.practice(n, size: size).makeCase()
            XCTAssertEqual(alibi.size, size)
            XCTAssertEqual(AlibiSolver(alibi).countSolutions(), 1)
            let report = AlibiSolver(alibi).solve(maxTier: 1)
            XCTAssertTrue(report.solved)
            XCTAssertFalse(report.steps.isEmpty)
        }
        let demo = AlibiLevel.practice(1, size: 5).makeCase()
        XCTAssertTrue(demo.allClues.contains { demo.floor.mask(for: $0.clue) != nil })
    }

    /// A skin changes words only: same solution, same rooms, same
    /// initials, and every classic room and noun has a name in every skin.
    func testSkinsKeepTheCase() {
        let alibi = AlibiLevel.practice(1, size: 5).makeCase()
        let rooms = Set(AlibiTheme.all.flatMap { $0.rooms.map(\.name) })
        for skin in AlibiSkin.all where skin != .classic {
            let told = alibi.skinned(skin)
            XCTAssertEqual(told.solution, alibi.solution)
            XCTAssertEqual(told.floor.rooms, alibi.floor.rooms)
            XCTAssertEqual(told.floor.artRoomNames, alibi.floor.artRoomNames)
            XCTAssertEqual(told.names.map(\.first), alibi.names.map(\.first), skin.id)
            XCTAssertEqual(Set(skin.rooms.keys), rooms, skin.id)
            XCTAssertEqual(skin.nouns.count, Furniture.allCases.count, skin.id)
            XCTAssertEqual(Set(skin.names.keys), Set("ABCDEFGHIJ"), skin.id)
        }
    }

    /// A themed house builds its own cases, told in its skin, and is never
    /// ranked.
    func testThemedHousesAreTheirOwn() {
        let manor = AlibiLevel.pack(.manor, index: 0).makeCase()
        // The country houses keep their ids, so progress and leaderboards hold.
        XCTAssertEqual(AlibiPack.houses.map(\.storeID), ["cottage.v1", "manor.v1", "hotel.v1"])
        XCTAssertEqual(Set(AlibiPack.all.map(\.storeID)).count, AlibiPack.all.count)
        for pack in AlibiPack.all where !pack.isRanked {
            let level = AlibiLevel.pack(pack, index: 0)
            XCTAssertEqual(level.skin, pack.skin)
            let alibi = level.makeCase()
            XCTAssertNotEqual(alibi.solution, manor.solution, pack.key)
            XCTAssertEqual(alibi.names, alibi.names.map { pack.skin.names[$0.first!]! }, pack.key)
            XCTAssertTrue(alibi.floor.artRoomNames.allSatisfy { pack.skin.rooms[$0] != nil }, pack.key)
            XCTAssertNil(AlibiLeaderboard.score(for: pack))
        }
    }

    /// A second tap on a placed person puts them down; only remove takes
    /// them off. Picking someone opens their case file.
    func testSecondTapNeverRemoves() {
        let level = AlibiLevel.pack(.cottage, index: 0)
        let game = AlibiGame(level: level, alibi: level.makeCase())
        let cell = (0..<game.alibi.size * game.alibi.size).first { game.alibi.floor.furniture[$0]?.blocks != true }!
        game.select(2)
        XCTAssertEqual(game.reading, 2)
        game.tap(cell)
        XCTAssertEqual(game.placement[2], cell)
        game.tap(cell)
        XCTAssertEqual(game.selected, 2)
        game.tap(cell)
        XCTAssertEqual(game.placement[2], cell)
        XCTAssertNil(game.selected)
        game.remove(2)
        XCTAssertNil(game.placement[2])
    }

    /// Blocking furniture refuses a person: nobody lands, the person stays
    /// in hand, and the status says why. Row and column clashes are told
    /// apart from broken clues.
    func testBlockedCellsRefuseAndRuleSetsSplit() {
        let level = AlibiLevel.pack(.manor, index: 0)
        let game = AlibiGame(level: level, alibi: level.makeCase())
        let floor = game.alibi.floor
        let blocked = (0..<floor.cellCount).first { floor.furniture[$0]?.blocks == true }!
        game.select(1)
        game.tap(blocked)
        XCTAssertNil(game.placement[1])
        XCTAssertEqual(game.selected, 1)
        XCTAssertNotNil(game.refusal)
        XCTAssertEqual(game.haptic.haptic, .warning)

        let free = (0..<floor.cellCount).filter { floor.furniture[$0]?.blocks != true }
        let first = free[0]
        let sameRow = free.first { $0 != first && floor.row($0) == floor.row(first) }!
        game.place(1, at: first)
        XCTAssertNil(game.refusal)
        game.place(2, at: sameRow)
        XCTAssertEqual(game.houseRulePeople, [1, 2])
        XCTAssertTrue(game.sharedLines.contains(cell: first))
        XCTAssertNotNil(game.houseRuleText)
    }

    /// Each move plays its house haptic: place is on, remove is off, undo
    /// plays the opposite of the move it takes back.
    func testMovesPlayTheirHaptic() {
        let level = AlibiLevel.pack(.cottage, index: 0)
        let game = AlibiGame(level: level, alibi: level.makeCase())
        let cell = (0..<game.alibi.size * game.alibi.size).first { game.alibi.floor.furniture[$0]?.blocks != true }!
        game.select(1)
        XCTAssertEqual(game.haptic.haptic, .tick)
        game.tap(cell)
        XCTAssertTrue(game.haptic.haptic == .on || game.haptic.haptic == .warning)
        game.remove(1)
        XCTAssertEqual(game.haptic.haptic, .off)
        game.undo()
        XCTAssertEqual(game.haptic.haptic, .on)
        game.undo()
        XCTAssertEqual(game.haptic.haptic, .off)
    }

    func testHintsSolveACase() {
        let level = AlibiLevel.pack(.manor, index: 0)
        let game = AlibiGame(level: level, alibi: level.makeCase())
        var guardCount = 0
        while game.phase == .placing, guardCount < 100 {
            guardCount += 1
            XCTAssertTrue(game.requestHint())
            XCTAssertTrue(game.requestHint())
            let hint = try! XCTUnwrap(game.hint)
            game.place(hint.person, at: hint.cell)
        }
        // The last person in place closes the case: no accusation step.
        XCTAssertEqual(game.phase, .solved)
        XCTAssertEqual(game.haptic.haptic, .success)
        XCTAssertEqual(AlibiRules.accused(in: game.alibi, placement: game.placement), game.alibi.murderer)
        XCTAssertEqual(game.stars, 2)
    }

    func testGuidedShadesBlockingFurnitureAndOccupiedLines() {
        let alibi = smallCase(clues: [[], [], [], []])
        let game = AlibiGame(level: .pack(.cottage, index: 0), alibi: alibi, helpLevel: .guided)
        let floor = alibi.floor

        // Starts with person 0 selected: only blocking furniture (cell 0) is shaded.
        XCTAssertEqual(game.unavailableCells, .cell(0))

        // Clearing selection hides the shade.
        game.selected = nil
        XCTAssertEqual(game.unavailableCells, 0)

        // Place person 0 at cell 1, then select person 1: blocks + lines through cell 1.
        game.place(0, at: 1)
        game.select(1)
        XCTAssertEqual(game.unavailableCells, .cell(0) | floor.lines(through: 1))

        // Re-selecting person 0 excludes their own row and column.
        game.select(0)
        XCTAssertEqual(game.unavailableCells, .cell(0))

        // Switching to Standard clears the shade; stars stay unaffected.
        game.helpLevel = .standard
        XCTAssertEqual(game.unavailableCells, 0)
        XCTAssertEqual(game.stars, 3)
    }

    func testStrictHidesBrokenCluesUntilEveryoneStands() {
        let alibi = smallCase(clues: [[], [.byWindow], [], []])
        let game = AlibiGame(level: .pack(.cottage, index: 0), alibi: alibi, helpLevel: .strict)
        let floor = alibi.floor

        game.place(0, at: 1)
        XCTAssertEqual(game.haptic.haptic, .on)

        // Bram at cell 4 breaks `.byWindow`, kept silent while others remain unplaced.
        game.place(1, at: 4)
        XCTAssertFalse(game.allPlaced)
        XCTAssertTrue(game.cluePeople.isEmpty)
        XCTAssertNil(game.clueText)
        XCTAssertTrue(game.brokenClues(of: 1).isEmpty)
        XCTAssertEqual(game.haptic.haptic, .on)

        // Row and column clashes still warn immediately in Strict.
        game.place(2, at: 6)
        XCTAssertEqual(game.houseRulePeople, [1, 2])
        XCTAssertEqual(game.sharedLines, floor.rowMasks[1])
        XCTAssertNotNil(game.houseRuleText)
        XCTAssertEqual(game.haptic.haptic, .warning)

        // Moving Cleo off the shared row and placing Dev completes the board and reveals the broken clue.
        game.place(2, at: 11)
        game.place(3, at: 14)
        XCTAssertEqual(game.phase, .placing)
        XCTAssertTrue(game.allPlaced)
        XCTAssertTrue(game.showsClueConflicts)
        XCTAssertEqual(game.cluePeople, [1])
        XCTAssertEqual(game.brokenClues(of: 1), [.byWindow])
        XCTAssertNotNil(game.clueText)
        XCTAssertEqual(game.haptic.haptic, .warning)
    }
}

import Foundation

// Writes a few ready-made ALIBI cases as JSON for the art studio
// (studio/alibi). The cases come from the app's own generator and seeds,
// so the studio draws exactly the boards the app plays.

struct Exported: Encodable {
    struct Person: Encodable {
        let name: String
        let cell: Int
        let clues: [String]
    }
    let id: String
    let title: String
    let size: Int
    let rooms: [Int]
    let roomNames: [String]
    let furniture: [String?]
    let windows: [Int]
    let people: [Person]
    let victim: Int
    let murderer: Int
}

func export(_ level: AlibiLevel) -> Exported {
    let alibi = level.makeCase()
    let floor = alibi.floor
    return Exported(
        id: level.id,
        title: level.title,
        size: floor.size,
        rooms: floor.rooms,
        roomNames: floor.roomNames,
        furniture: floor.furniture.map { $0?.rawValue },
        windows: floor.windows.cells,
        people: (0..<alibi.people).map { p in
            .init(name: alibi.names[p], cell: alibi.solution[p], clues: alibi.clues[p].map { alibi.text($0, of: p) })
        },
        victim: alibi.victim,
        murderer: alibi.murderer
    )
}

let levels: [AlibiLevel] = [
    .pack(.cottage, index: 0), .pack(.cottage, index: 1),
    .pack(.manor, index: 0), .pack(.manor, index: 1),
    .pack(.hotel, index: 0),
]
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
let data = try encoder.encode(levels.map(export))
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("wrote \(levels.count) cases to \(CommandLine.arguments[1])")

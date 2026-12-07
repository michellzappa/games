import Foundation

/// Cell sets are bit masks: bit `row * size + column`. The largest board is
/// 8 by 8, so one `UInt64` holds any set of cells.
typealias CellMask = UInt64

extension CellMask {
    /// The cells in the mask, lowest index first.
    var cells: [Int] {
        var result: [Int] = []
        var rest = self
        while rest != 0 {
            result.append(rest.trailingZeroBitCount)
            rest &= rest - 1
        }
        return result
    }

    static func cell(_ index: Int) -> CellMask { 1 << CellMask(index) }

    func contains(cell index: Int) -> Bool { self & .cell(index) != 0 }
}

/// A piece of furniture on one cell. Blocking furniture holds nobody.
enum Furniture: String, CaseIterable, Codable, Hashable {
    case table, bookcase, plant, piano, stove, bath, desk
    case chair, sofa, bed, rug, bench

    var blocks: Bool {
        switch self {
        case .table, .bookcase, .plant, .piano, .stove, .bath, .desk: true
        case .chair, .sofa, .bed, .rug, .bench: false
        }
    }

    /// "a chair", for clue text, in the current skin.
    var noun: String { AlibiSkin.current.nouns[self] ?? classicNoun }

    /// "a chair" in the country house.
    var classicNoun: String {
        switch self {
        case .table: "a table"
        case .bookcase: "a bookcase"
        case .plant: "a plant"
        case .piano: "the piano"
        case .stove: "the stove"
        case .bath: "the bath"
        case .desk: "a desk"
        case .chair: "a chair"
        case .sofa: "a sofa"
        case .bed: "a bed"
        case .rug: "a rug"
        case .bench: "a bench"
        }
    }

    /// The verb phrase for standing on a seat: "sat on a chair".
    var onPhrase: String {
        switch self {
        case .bed: "was lying on \(noun)"
        case .rug: "was standing on \(noun)"
        default: "was sitting on \(noun)"
        }
    }

    /// "Chair", for the legend: the noun without its article.
    var name: String {
        let words = noun.split(separator: " ", maxSplits: 1)
        let bare = words.count == 2 ? String(words[1]) : noun
        return bare.prefix(1).uppercased() + bare.dropFirst()
    }

    var symbol: String {
        switch self {
        case .table: "table.furniture.fill"
        case .bookcase: "books.vertical.fill"
        case .plant: "leaf.fill"
        case .piano: "pianokeys"
        case .stove: "oven.fill"
        case .bath: "bathtub.fill"
        case .desk: "studentdesk"
        case .chair: "chair.fill"
        case .sofa: "sofa.fill"
        case .bed: "bed.double.fill"
        case .rug: "square.dashed"
        case .bench: "chair.lounge.fill"
        }
    }
}

/// The floor plan: rooms, furniture and windows. Every set the solver needs
/// is computed once here.
struct Floor: Equatable {
    let size: Int
    /// Room index per cell.
    let rooms: [Int]
    let furniture: [Furniture?]
    /// Edge cells that have a window.
    let windows: CellMask
    let roomNames: [String]
    /// The country-house room names, which pick each room's floor and wall
    /// art whatever the skin calls the room.
    var artRoomNames: [String]
    /// "in" or "on", per room: on the terrace, in the kitchen.
    let roomPrepositions: [String]

    let standable: CellMask
    let roomMasks: [CellMask]
    let rowMasks: [CellMask]
    let columnMasks: [CellMask]
    let corners: CellMask

    init(size: Int, rooms: [Int], furniture: [Furniture?], windows: CellMask, roomNames: [String], roomPrepositions: [String]? = nil) {
        precondition(size >= 3 && size <= 8, "boards are 3 to 8 cells wide")
        precondition(rooms.count == size * size && furniture.count == size * size)
        self.size = size
        self.rooms = rooms
        self.furniture = furniture
        self.windows = windows
        self.roomNames = roomNames
        self.artRoomNames = roomNames
        self.roomPrepositions = roomPrepositions ?? roomNames.map { _ in "in" }

        var standable: CellMask = 0
        var roomMasks = [CellMask](repeating: 0, count: roomNames.count)
        var rowMasks = [CellMask](repeating: 0, count: size)
        var columnMasks = [CellMask](repeating: 0, count: size)
        for cell in 0..<(size * size) {
            let bit = CellMask.cell(cell)
            if furniture[cell]?.blocks != true { standable |= bit }
            roomMasks[rooms[cell]] |= bit
            rowMasks[cell / size] |= bit
            columnMasks[cell % size] |= bit
        }
        self.standable = standable
        self.roomMasks = roomMasks
        self.rowMasks = rowMasks
        self.columnMasks = columnMasks
        let last = size - 1
        corners = .cell(0) | .cell(last) | .cell(last * size) | .cell(last * size + last)
    }

    var cellCount: Int { size * size }

    /// "in the kitchen", "on the terrace".
    func roomPhrase(_ room: Int) -> String {
        "\(roomPrepositions[room]) the \(roomNames[room].lowercased())"
    }

    var roomCount: Int { roomNames.count }

    /// Where each room's name goes: the first row of the room, at the
    /// start of its longest run of cells in that row, and how many cells
    /// wide the label may be. A row with a run of two or more wins over an
    /// earlier row with a single cell.
    func labelAnchors() -> [(room: Int, cell: Int, width: Int)] {
        (0..<roomCount).map { room in
            var fallback: (Int, Int)?
            for r in 0..<size {
                var best: (start: Int, length: Int)?
                var c = 0
                while c < size {
                    guard rooms[r * size + c] == room else { c += 1; continue }
                    let start = c
                    while c < size, rooms[r * size + c] == room { c += 1 }
                    if best == nil || c - start > best!.length { best = (start, c - start) }
                }
                guard let best else { continue }
                if best.length >= 2 { return (room, r * size + best.start, best.length) }
                if fallback == nil { fallback = (r * size + best.start, 1) }
            }
            return (room, fallback!.0, fallback!.1)
        }
    }

    func row(_ cell: Int) -> Int { cell / size }
    func column(_ cell: Int) -> Int { cell % size }

    /// Up, down, left, right.
    func neighbors(_ cell: Int) -> [Int] {
        let r = row(cell), c = column(cell)
        var result: [Int] = []
        if r > 0 { result.append(cell - size) }
        if r < size - 1 { result.append(cell + size) }
        if c > 0 { result.append(cell - 1) }
        if c < size - 1 { result.append(cell + 1) }
        return result
    }

    /// The row and column through a cell.
    func lines(through cell: Int) -> CellMask {
        rowMasks[row(cell)] | columnMasks[column(cell)]
    }

    func furnitureMask(_ kind: Furniture) -> CellMask {
        var mask: CellMask = 0
        for cell in 0..<cellCount where furniture[cell] == kind { mask |= .cell(cell) }
        return mask
    }

    func besideMask(_ kind: Furniture) -> CellMask {
        var mask: CellMask = 0
        for cell in 0..<cellCount where neighbors(cell).contains(where: { furniture[$0] == kind }) {
            mask |= .cell(cell)
        }
        return mask
    }

    /// The cells where a one-person clue is true, or nil for a clue that
    /// depends on other people.
    func mask(for clue: Clue) -> CellMask? {
        switch clue {
        case .inRoom(let room): roomMasks[room]
        case .notInRoom(let room): ~roomMasks[room] & fullMask
        case .onFurniture(let kind): furnitureMask(kind)
        case .besideFurniture(let kind): besideMask(kind)
        case .byWindow: windows
        case .inCorner: corners
        default: nil
        }
    }

    var fullMask: CellMask {
        cellCount == 64 ? .max : (1 << CellMask(cellCount)) - 1
    }
}

/// One clue about one person. The owner is the person the clue sits on;
/// a partner is another person index.
enum Clue: Hashable, Codable {
    // One person, a set of cells.
    case inRoom(Int)
    case notInRoom(Int)
    case onFurniture(Furniture)
    case besideFurniture(Furniture)
    case byWindow
    case inCorner
    // How many people share the owner's room.
    case alone
    case inCompany(Int)
    // Two people.
    case sameRoom(Int)
    case otherRoom(Int)
    case northOf(Int)
    case westOf(Int)
    case diagonalTo(Int)

    var partner: Int? {
        switch self {
        case .sameRoom(let p), .otherRoom(let p), .northOf(let p), .westOf(let p), .diagonalTo(let p): p
        default: nil
        }
    }

    /// Others in the owner's room, for the count clues.
    var company: Int? {
        switch self {
        case .alone: 0
        case .inCompany(let k): k
        default: nil
        }
    }

    /// The owner at `a`, the partner at `b`.
    func pairHolds(_ a: Int, _ b: Int, on floor: Floor) -> Bool {
        switch self {
        case .sameRoom: floor.rooms[a] == floor.rooms[b]
        case .otherRoom: floor.rooms[a] != floor.rooms[b]
        case .northOf: floor.row(a) < floor.row(b)
        case .westOf: floor.column(a) < floor.column(b)
        case .diagonalTo: abs(floor.row(a) - floor.row(b)) == 1 && abs(floor.column(a) - floor.column(b)) == 1
        default: true
        }
    }

    /// The clue as the case file reads it.
    func text(owner: String, names: [String], floor: Floor) -> String {
        switch self {
        case .inRoom(let room): "\(owner) was \(floor.roomPhrase(room))."
        case .notInRoom(let room): "\(owner) was not \(floor.roomPhrase(room))."
        case .onFurniture(let kind): "\(owner) \(kind.onPhrase)."
        case .besideFurniture(let kind): "\(owner) was next to \(kind.noun)."
        case .byWindow: "\(owner) was by \(AlibiSkin.current.window)."
        case .inCorner: "\(owner) was in a corner of \(AlibiSkin.current.house)."
        case .alone: "\(owner) was alone in the room."
        case .inCompany(let k): k == 1
            ? "\(owner) was in a room with one other person."
            : "\(owner) was in a room with \(Self.number(k)) other people."
        case .sameRoom(let p): "\(owner) was in the same room as \(names[p])."
        case .otherRoom(let p): "\(owner) and \(names[p]) were in different rooms."
        case .northOf(let p): "\(owner) was further north than \(names[p])."
        case .westOf(let p): "\(owner) was further west than \(names[p])."
        case .diagonalTo(let p): "\(owner) was diagonally next to \(names[p])."
        }
    }

    static func number(_ k: Int) -> String {
        ["no", "one", "two", "three", "four", "five", "six", "seven"][min(k, 7)]
    }
}

/// A complete case: the floor, the people, their clues and the answer.
struct AlibiCase: Equatable {
    let floor: Floor
    let names: [String]
    let victim: Int
    /// Clues per person, in display order.
    let clues: [[Clue]]
    /// The cell of each person.
    let solution: [Int]

    var size: Int { floor.size }
    var people: Int { names.count }

    /// The other person in the victim's room.
    var murderer: Int {
        let room = floor.rooms[solution[victim]]
        return (0..<people).first { $0 != victim && floor.rooms[solution[$0]] == room }!
    }

    /// Every clue with its owner, flattened.
    var allClues: [(owner: Int, clue: Clue)] {
        clues.enumerated().flatMap { owner, list in list.map { (owner, $0) } }
    }

    func text(_ clue: Clue, of owner: Int) -> String {
        clue.text(owner: names[owner], names: names, floor: floor)
    }
}

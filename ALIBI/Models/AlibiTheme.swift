import Foundation

/// A theme is data: room kinds with their furniture, and the names of the
/// people. Changing a theme changes every case built from it, so a change
/// ships as a new pack (see `AlibiPack`).
struct AlibiTheme: Equatable {
    struct RoomKind: Equatable {
        let name: String
        /// Drawn at random for a furnished cell. Repeats weight the draw.
        let furniture: [Furniture]
        /// "in" for most rooms, "on" for a porch or a terrace.
        var preposition = "in"
    }

    let id: String
    let rooms: [RoomKind]
    /// Ten names, A to J, so every token reads by its initial. The initial
    /// picks the sprite, so each name matches its sprite's gender
    /// (`AlibiSkin.genders`): a man's name on a man, a woman's on a woman.
    let names: [String]

    static let cottage = AlibiTheme(
        id: "cottage",
        rooms: [
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .chair, .chair, .rug]),
            RoomKind(name: "Parlour", furniture: [.sofa, .chair, .rug, .plant, .bookcase]),
            RoomKind(name: "Bedroom", furniture: [.bed, .bed, .rug, .chair, .plant]),
            RoomKind(name: "Study", furniture: [.desk, .chair, .bookcase, .rug]),
            RoomKind(name: "Pantry", furniture: [.table, .bench, .rug]),
            RoomKind(name: "Porch", furniture: [.bench, .plant, .chair], preposition: "on"),
        ],
        names: ["Alf", "Bess", "Cal", "Dot", "Elsie", "Finn", "Gus", "Hattie", "Ike", "Jack"]
    )

    static let manor = AlibiTheme(
        id: "manor",
        rooms: [
            RoomKind(name: "Library", furniture: [.bookcase, .bookcase, .chair, .rug, .desk]),
            RoomKind(name: "Dining room", furniture: [.table, .table, .chair, .chair, .plant]),
            RoomKind(name: "Drawing room", furniture: [.sofa, .sofa, .piano, .rug, .chair]),
            RoomKind(name: "Conservatory", furniture: [.plant, .plant, .bench, .chair]),
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .bench, .rug]),
            RoomKind(name: "Bedroom", furniture: [.bed, .rug, .chair, .bath]),
            RoomKind(name: "Gallery", furniture: [.bench, .rug, .plant]),
        ],
        names: ["Arthur", "Beatrice", "Cedric", "Daphne", "Edith", "Felix", "Gerald", "Harriet", "Ivor", "Jasper"]
    )

    static let hotel = AlibiTheme(
        id: "hotel",
        rooms: [
            RoomKind(name: "Lobby", furniture: [.sofa, .plant, .rug, .bench, .table]),
            RoomKind(name: "Bar", furniture: [.table, .chair, .chair, .piano]),
            RoomKind(name: "Ballroom", furniture: [.rug, .rug, .piano, .chair]),
            RoomKind(name: "Suite", furniture: [.bed, .sofa, .bath, .rug]),
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .bench]),
            RoomKind(name: "Spa", furniture: [.bath, .bench, .plant, .rug]),
            RoomKind(name: "Reading room", furniture: [.bookcase, .chair, .desk, .rug]),
            RoomKind(name: "Lounge", furniture: [.sofa, .chair, .table, .plant]),
            RoomKind(name: "Terrace", furniture: [.bench, .plant, .chair], preposition: "on"),
        ],
        names: ["Anton", "Bianca", "Claude", "Delphine", "Eva", "Frank", "Gustav", "Hedda", "Igor", "Jules"]
    )

    // The themed houses. Rooms carry country-house names so each room
    // keeps its art slots; `AlibiSkin` renames them. What makes a themed
    // house its own is the choice of rooms and the furniture in them.

    static let neon = AlibiTheme(
        id: "neon",
        rooms: [
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .chair, .bench]),
            RoomKind(name: "Library", furniture: [.bookcase, .bookcase, .desk, .chair]),
            RoomKind(name: "Drawing room", furniture: [.piano, .chair, .chair, .rug, .sofa]),
            RoomKind(name: "Conservatory", furniture: [.plant, .plant, .bench, .rug]),
            RoomKind(name: "Study", furniture: [.bookcase, .desk, .chair]),
            RoomKind(name: "Bar", furniture: [.table, .chair, .piano, .sofa]),
            RoomKind(name: "Porch", furniture: [.bench, .plant, .rug]),
        ],
        names: manor.names
    )

    static let space = AlibiTheme(
        id: "space",
        rooms: [
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .chair]),
            RoomKind(name: "Bedroom", furniture: [.bed, .bed, .rug]),
            RoomKind(name: "Conservatory", furniture: [.plant, .plant, .bench]),
            RoomKind(name: "Study", furniture: [.desk, .chair, .bookcase]),
            RoomKind(name: "Spa", furniture: [.bath, .bed, .chair]),
            RoomKind(name: "Lobby", furniture: [.bench, .bench, .rug, .table]),
            RoomKind(name: "Drawing room", furniture: [.sofa, .chair, .rug, .plant]),
        ],
        names: manor.names
    )

    static let liner = AlibiTheme(
        id: "liner",
        rooms: [
            RoomKind(name: "Ballroom", furniture: [.piano, .rug, .rug, .chair]),
            RoomKind(name: "Dining room", furniture: [.table, .table, .chair, .chair]),
            RoomKind(name: "Suite", furniture: [.bed, .sofa, .bath, .rug]),
            RoomKind(name: "Bar", furniture: [.table, .chair, .piano]),
            RoomKind(name: "Library", furniture: [.bookcase, .desk, .chair]),
            RoomKind(name: "Terrace", furniture: [.chair, .chair, .bench, .plant]),
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .bench]),
        ],
        names: manor.names
    )

    static let masque = AlibiTheme(
        id: "masque",
        rooms: [
            RoomKind(name: "Ballroom", furniture: [.rug, .rug, .piano, .chair]),
            RoomKind(name: "Dining room", furniture: [.table, .table, .chair]),
            RoomKind(name: "Drawing room", furniture: [.sofa, .chair, .rug]),
            RoomKind(name: "Conservatory", furniture: [.plant, .bench, .plant]),
            RoomKind(name: "Suite", furniture: [.bed, .sofa, .rug]),
            RoomKind(name: "Spa", furniture: [.bath, .plant, .bench]),
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .bench]),
        ],
        names: manor.names
    )

    static let west = AlibiTheme(
        id: "west",
        rooms: [
            RoomKind(name: "Bar", furniture: [.table, .table, .chair, .piano]),
            RoomKind(name: "Drawing room", furniture: [.piano, .table, .chair, .rug]),
            RoomKind(name: "Bedroom", furniture: [.bed, .bed, .bench]),
            RoomKind(name: "Reading room", furniture: [.desk, .bookcase, .chair]),
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .bench]),
            RoomKind(name: "Conservatory", furniture: [.bench, .plant, .plant]),
            RoomKind(name: "Porch", furniture: [.bench, .chair, .plant]),
        ],
        names: manor.names
    )

    static let tomb = AlibiTheme(
        id: "tomb",
        rooms: [
            RoomKind(name: "Suite", furniture: [.bath, .bench, .rug]),
            RoomKind(name: "Reading room", furniture: [.bench, .bench, .bookcase]),
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .chair]),
            RoomKind(name: "Study", furniture: [.desk, .table, .chair]),
            RoomKind(name: "Bedroom", furniture: [.bed, .bed, .rug]),
            RoomKind(name: "Conservatory", furniture: [.plant, .plant, .rug]),
            RoomKind(name: "Porch", furniture: [.bench, .table, .rug]),
        ],
        names: manor.names
    )

    static let haunt = AlibiTheme(
        id: "haunt",
        rooms: [
            RoomKind(name: "Dining room", furniture: [.table, .table, .chair]),
            RoomKind(name: "Library", furniture: [.bookcase, .bookcase, .desk]),
            RoomKind(name: "Spa", furniture: [.bath, .bath, .bench]),
            RoomKind(name: "Study", furniture: [.desk, .table, .stove]),
            RoomKind(name: "Suite", furniture: [.bed, .rug, .chair]),
            RoomKind(name: "Conservatory", furniture: [.plant, .plant, .bench]),
            RoomKind(name: "Drawing room", furniture: [.piano, .chair, .rug]),
        ],
        names: manor.names
    )

    static let chalet = AlibiTheme(
        id: "chalet",
        rooms: [
            RoomKind(name: "Kitchen", furniture: [.stove, .table, .chair]),
            RoomKind(name: "Drawing room", furniture: [.sofa, .piano, .rug, .plant]),
            RoomKind(name: "Bedroom", furniture: [.bed, .bed, .rug]),
            RoomKind(name: "Spa", furniture: [.bath, .bench]),
            RoomKind(name: "Lobby", furniture: [.bench, .bench, .chair]),
            RoomKind(name: "Lounge", furniture: [.sofa, .chair, .rug]),
            RoomKind(name: "Bar", furniture: [.table, .chair, .chair]),
        ],
        names: manor.names
    )

    /// The themes of the themed packs, by `AlibiSkin` id.
    static let themed: [String: AlibiTheme] = [
        "neon": .neon, "space": .space, "liner": .liner, "masque": .masque,
        "west": .west, "tomb": .tomb, "haunt": .haunt, "chalet": .chalet,
    ]

    /// The country-house themes: the daily and the title house draw from these.
    static let all: [AlibiTheme] = [.cottage, .manor, .hotel]
}

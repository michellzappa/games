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

    static let all: [AlibiTheme] = [.cottage, .manor, .hotel]
}

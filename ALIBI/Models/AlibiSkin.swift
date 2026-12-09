import Foundation

/// The setting a themed house is drawn and told in (`AlibiPack.skin`). A
/// skin changes only words and art, never a rule or a solution: names
/// keep their initial (so the sprite and the token letter stay), each room
/// keeps its floor and wall slots, and each furniture piece keeps whether it
/// blocks. The art is baked per skin from `studio/alibi/sheets/<id>`.
///
/// The country house and the ski chalet are free (`isFree`). Every other
/// theme opens with the support purchase (`alibi.support`), as do their
/// app icons.
struct AlibiSkin: Equatable, Identifiable {
    let id: String
    let title: String
    /// One line for the theme list.
    let tagline: String
    /// The small, medium and large house.
    let houses: [String]
    /// Asset name prefix: "alibi" for the classic art, "alibi-neon" and so on.
    let assetPrefix: String
    /// A to J: the name for each initial.
    let names: [Character: String]
    /// Classic room name to (name, preposition).
    let rooms: [String: (String, String)]
    let nouns: [Furniture: String]
    let window: String
    let house: String

    static func == (a: AlibiSkin, b: AlibiSkin) -> Bool { a.id == b.id }

    /// The skin of the case on screen. `AlibiGameView` sets it before the
    /// case draws; the title screen sets it back to the country house.
    /// Clue words, art and chrome read it.
    nonisolated(unsafe) static var current: AlibiSkin = .classic

    func name(for classic: String) -> String {
        classic.first.flatMap { names[$0] } ?? classic
    }

    static let classic = AlibiSkin(
        id: "classic", title: "Country house", tagline: "Cottages, manors and grand hotels.", houses: ["Cottage", "Manor", "Grand Hotel"], assetPrefix: "alibi",
        names: [:], rooms: [:], nouns: [:], window: "a window", house: "the house"
    )

    static let neon = AlibiSkin(
        id: "neon", title: "Neon megablock", tagline: "A rainy tower block at night.", houses: ["Capsule hotel", "Megablock", "Arcology"], assetPrefix: "alibi-neon",
        names: ["A": "Axel", "B": "Bree", "C": "Cruz", "D": "Dahlia", "E": "Eve", "F": "Freya", "G": "Gage", "H": "Hana", "I": "Ivy", "J": "Jax"],
        rooms: [
            "Kitchen": ("Noodle bar", "in"), "Parlour": ("Lounge pod", "in"), "Bedroom": ("Capsule", "in"),
            "Study": ("Server room", "in"), "Pantry": ("Vat room", "in"), "Porch": ("Rooftop", "on"),
            "Library": ("Data vault", "in"), "Dining room": ("Street kitchen", "in"), "Drawing room": ("Arcade", "in"),
            "Conservatory": ("Hydro garden", "in"), "Gallery": ("Holo gallery", "in"), "Lobby": ("Lift lobby", "in"),
            "Bar": ("Synth bar", "in"), "Ballroom": ("Club floor", "on"), "Suite": ("Penthouse", "in"),
            "Spa": ("Clinic", "in"), "Reading room": ("Archive", "in"), "Lounge": ("Chill deck", "on"),
            "Terrace": ("Skybridge", "on"),
        ],
        nouns: [
            .table: "a vending machine", .bookcase: "a server rack", .plant: "a neon bonsai", .piano: "the synth rig",
            .stove: "the wok station", .bath: "the cryo tub", .desk: "a terminal", .chair: "a gaming chair",
            .sofa: "a pod couch", .bed: "a capsule bunk", .rug: "a floor grate", .bench: "a transit bench",
        ],
        window: "a window", house: "the block"
    )

    static let space = AlibiSkin(
        id: "space", title: "Space station", tagline: "An orbital station, far from help.", houses: ["Outpost", "Station", "Mothership"], assetPrefix: "alibi-space",
        names: ["A": "Apollo", "B": "Bix", "C": "Cassie", "D": "Delia", "E": "Esme", "F": "Flora", "G": "Gideon", "H": "Hera", "I": "Iris", "J": "Jonas"],
        rooms: [
            "Kitchen": ("Galley", "in"), "Parlour": ("Rec room", "in"), "Bedroom": ("Bunks", "in"),
            "Study": ("Nav room", "in"), "Pantry": ("Stores", "in"), "Porch": ("Airlock", "in"),
            "Library": ("Archive", "in"), "Dining room": ("Mess hall", "in"), "Drawing room": ("Observation deck", "on"),
            "Conservatory": ("Hydroponics", "in"), "Gallery": ("Spine", "in"), "Lobby": ("Docking ring", "on"),
            "Bar": ("Canteen", "in"), "Ballroom": ("Zero-g dome", "in"), "Suite": ("Captain's cabin", "in"),
            "Spa": ("Med bay", "in"), "Reading room": ("Comms room", "in"), "Lounge": ("Lounge", "in"),
            "Terrace": ("Sun deck", "on"),
        ],
        nouns: [
            .table: "a console", .bookcase: "a parts locker", .plant: "a hydro pod", .piano: "the reactor",
            .stove: "the food printer", .bath: "the decon shower", .desk: "a nav desk", .chair: "a crash seat",
            .sofa: "a crew couch", .bed: "a sleep pod", .rug: "a deck hatch", .bench: "a cargo crate",
        ],
        window: "a porthole", house: "the station"
    )

    static let liner = AlibiSkin(
        id: "liner", title: "Ocean liner", tagline: "A 1920s ocean liner at sea.", houses: ["Steam yacht", "Ocean liner", "Flagship"], assetPrefix: "alibi-liner",
        names: ["A": "Albert", "B": "Blanche", "C": "Cornelius", "D": "Daisy", "E": "Ernest", "F": "Fitz", "G": "Gilbert", "H": "Hazel", "I": "Isaac", "J": "Julius"],
        rooms: [
            "Kitchen": ("Galley", "in"), "Parlour": ("Smoking room", "in"), "Bedroom": ("Stateroom", "in"),
            "Study": ("Purser's office", "in"), "Pantry": ("Cold store", "in"), "Porch": ("Promenade", "on"),
            "Library": ("Writing room", "in"), "Dining room": ("Grand saloon", "in"), "Drawing room": ("Palm court", "in"),
            "Conservatory": ("Winter garden", "in"), "Gallery": ("Grand stair", "on"), "Lobby": ("Embarkation hall", "in"),
            "Bar": ("Cocktail bar", "in"), "Ballroom": ("Ballroom", "in"), "Suite": ("Parlour suite", "in"),
            "Spa": ("Turkish bath", "in"), "Reading room": ("Chart room", "in"), "Lounge": ("Lounge", "in"),
            "Terrace": ("Sun deck", "on"),
        ],
        nouns: [
            .table: "a card table", .bookcase: "a cabinet", .plant: "a potted palm", .piano: "the grand piano",
            .stove: "the range", .bath: "the bathtub", .desk: "a writing desk", .chair: "a deck chair",
            .sofa: "a chaise", .bed: "a berth", .rug: "a deco rug", .bench: "a steamer trunk",
        ],
        window: "a porthole", house: "the ship"
    )

    static let masque = AlibiSkin(
        id: "masque", title: "Masquerade", tagline: "A masked ball in a Venetian palazzo.", houses: ["Ridotto", "Palazzo", "Ducal palace"], assetPrefix: "alibi-masque",
        names: ["A": "Alvise", "B": "Bianca", "C": "Cosimo", "D": "Domenico", "E": "Elena", "F": "Fabrizio", "G": "Giacomo", "H": "Hortensia", "I": "Ippolito", "J": "Jacopo"],
        rooms: [
            "Kitchen": ("Cucina", "in"), "Parlour": ("Salotto", "in"), "Bedroom": ("Bedchamber", "in"),
            "Study": ("Cabinet", "in"), "Pantry": ("Cellar", "in"), "Porch": ("Jetty", "on"),
            "Library": ("Map room", "in"), "Dining room": ("Banquet hall", "in"), "Drawing room": ("Mirror room", "in"),
            "Conservatory": ("Loggia", "in"), "Gallery": ("Portego", "in"), "Lobby": ("Androne", "in"),
            "Bar": ("Wine room", "in"), "Ballroom": ("Ballroom", "in"), "Suite": ("Silk suite", "in"),
            "Spa": ("Bath house", "in"), "Reading room": ("Studiolo", "in"), "Lounge": ("Card room", "in"),
            "Terrace": ("Altana", "on"),
        ],
        nouns: [
            .table: "a banquet table", .bookcase: "a curio cabinet", .plant: "an orange tree", .piano: "the harpsichord",
            .stove: "the hearth", .bath: "the fountain", .desk: "a lectern", .chair: "a gilt chair",
            .sofa: "a settee", .bed: "a canopy bed", .rug: "a carpet", .bench: "a carved chest",
        ],
        window: "a window", house: "the palazzo"
    )

    static let west = AlibiSkin(
        id: "west", title: "Frontier town", tagline: "A dusty frontier town.", houses: ["Trading post", "Saloon", "Railroad hotel"], assetPrefix: "alibi-west",
        names: ["A": "Abner", "B": "Belle", "C": "Cody", "D": "Dolly", "E": "Etta", "F": "Floyd", "G": "Gus", "H": "Hattie", "I": "Ike", "J": "Jeb"],
        rooms: [
            "Kitchen": ("Cookhouse", "in"), "Parlour": ("Front room", "in"), "Bedroom": ("Bunkhouse", "in"),
            "Study": ("Telegraph office", "in"), "Pantry": ("Store room", "in"), "Porch": ("Boardwalk", "on"),
            "Library": ("Land office", "in"), "Dining room": ("Chuck hall", "in"), "Drawing room": ("Saloon", "in"),
            "Conservatory": ("Corral", "in"), "Gallery": ("Hall", "in"), "Lobby": ("Hotel lobby", "in"),
            "Bar": ("Bar", "in"), "Ballroom": ("Dance hall", "in"), "Suite": ("Best room", "in"),
            "Spa": ("Bathhouse", "in"), "Reading room": ("Bank", "in"), "Lounge": ("Card room", "in"),
            "Terrace": ("Balcony", "on"),
        ],
        nouns: [
            .table: "a poker table", .bookcase: "a gun cabinet", .plant: "a cactus", .piano: "the saloon piano",
            .stove: "the pot-belly stove", .bath: "the washtub", .desk: "a rolltop desk", .chair: "a ladder-back chair",
            .sofa: "a settee", .bed: "an iron bed", .rug: "a cowhide rug", .bench: "a barrel",
        ],
        window: "a window", house: "the town"
    )

    static let tomb = AlibiSkin(
        id: "tomb", title: "Desert dig", tagline: "A desert dig in a painted tomb.", houses: ["Dig camp", "Tomb", "Pyramid"], assetPrefix: "alibi-tomb",
        names: ["A": "Archie", "B": "Bea", "C": "Cyrus", "D": "Daphne", "E": "Esther", "F": "Farida", "G": "Gideon", "H": "Hester", "I": "Ishaq", "J": "Jasper"],
        rooms: [
            "Kitchen": ("Cook tent", "in"), "Parlour": ("Mess tent", "in"), "Bedroom": ("Sleeping tent", "in"),
            "Study": ("Map tent", "in"), "Pantry": ("Supply tent", "in"), "Porch": ("Dig site", "on"),
            "Library": ("Scroll room", "in"), "Dining room": ("Offering hall", "in"), "Drawing room": ("Antechamber", "in"),
            "Conservatory": ("Oasis", "in"), "Gallery": ("Passage", "in"), "Lobby": ("Entrance shaft", "in"),
            "Bar": ("Canteen", "in"), "Ballroom": ("Pillared hall", "in"), "Suite": ("Burial chamber", "in"),
            "Spa": ("Well room", "in"), "Reading room": ("Treasury", "in"), "Lounge": ("Shrine", "in"),
            "Terrace": ("Ridge", "on"),
        ],
        nouns: [
            .table: "a camp table", .bookcase: "a crate stack", .plant: "a date palm", .piano: "the altar",
            .stove: "the cook fire", .bath: "the sarcophagus", .desk: "a field desk", .chair: "a camp chair",
            .sofa: "a divan", .bed: "a camp cot", .rug: "a reed mat", .bench: "a chest",
        ],
        window: "an opening", house: "the dig"
    )

    static let haunt = AlibiSkin(
        id: "haunt", title: "Haunted castle", tagline: "A gothic castle on a stormy night.", houses: ["Gatehouse", "Castle", "Citadel"], assetPrefix: "alibi-haunt",
        names: ["A": "Ambrose", "B": "Beatrix", "C": "Crispin", "D": "Drusilla", "E": "Euphemia", "F": "Fergus", "G": "Grimsby", "H": "Hecate", "I": "Ignatius", "J": "Jeremiah"],
        rooms: [
            "Kitchen": ("Scullery", "in"), "Parlour": ("Seance room", "in"), "Bedroom": ("Tower room", "in"),
            "Study": ("Laboratory", "in"), "Pantry": ("Larder", "in"), "Porch": ("Battlements", "on"),
            "Library": ("Forbidden library", "in"), "Dining room": ("Great hall", "in"), "Drawing room": ("Organ loft", "in"),
            "Conservatory": ("Dead garden", "in"), "Gallery": ("Portrait gallery", "in"), "Lobby": ("Gatehouse", "in"),
            "Bar": ("Wine cellar", "in"), "Ballroom": ("Ghost ballroom", "in"), "Suite": ("Master chamber", "in"),
            "Spa": ("Crypt", "in"), "Reading room": ("Chapel", "in"), "Lounge": ("Armoury", "in"),
            "Terrace": ("Ramparts", "on"),
        ],
        nouns: [
            .table: "a candle table", .bookcase: "a dusty bookcase", .plant: "a dead tree", .piano: "the pipe organ",
            .stove: "the cauldron", .bath: "the coffin", .desk: "a scrying desk", .chair: "a black chair",
            .sofa: "a velvet settee", .bed: "a four-poster", .rug: "a bearskin", .bench: "an iron trunk",
        ],
        window: "a window", house: "the castle"
    )

    static let chalet = AlibiSkin(
        id: "chalet", title: "Ski chalet", tagline: "A snowed-in chalet at Christmas.", houses: ["Mountain hut", "Chalet", "Grand lodge"], assetPrefix: "alibi-chalet",
        names: ["A": "Anders", "B": "Britta", "C": "Clio", "D": "Dagny", "E": "Elsa", "F": "Fritz", "G": "Greta", "H": "Hugo", "I": "Ingrid", "J": "Jakob"],
        rooms: [
            "Kitchen": ("Kitchen", "in"), "Parlour": ("Snug", "in"), "Bedroom": ("Bunk room", "in"),
            "Study": ("Study", "in"), "Pantry": ("Boot room", "in"), "Porch": ("Veranda", "on"),
            "Library": ("Library", "in"), "Dining room": ("Dining room", "in"), "Drawing room": ("Great room", "in"),
            "Conservatory": ("Sun room", "in"), "Gallery": ("Landing", "on"), "Lobby": ("Ski room", "in"),
            "Bar": ("Apres bar", "in"), "Ballroom": ("Fondue hall", "in"), "Suite": ("Loft", "in"),
            "Spa": ("Sauna", "in"), "Reading room": ("Games room", "in"), "Lounge": ("Fireside room", "in"),
            "Terrace": ("Hot tub deck", "on"),
        ],
        nouns: [
            .table: "a cocoa table", .bookcase: "a pine shelf", .plant: "the Christmas tree", .piano: "the piano",
            .stove: "the tiled stove", .bath: "the hot tub", .desk: "a writing desk", .chair: "a red chair",
            .sofa: "a plaid sofa", .bed: "a bunk", .rug: "a sheepskin", .bench: "a ski bench",
        ],
        window: "a window", house: "the chalet"
    )

    /// The gender of sprites A to J in each skin's people sheet: M, F, or
    /// X for a figure with none (the space robot). The sprite comes from the
    /// name's initial, so every name list follows this.
    static let genders: [String: String] = [
        "classic": "MFMFFMMFMM",
        "neon": "MFMFFFMFFM",
        "space": "MXFFFFMFFM",
        "liner": "MFMFMMMFMM",
        "masque": "MFMMFMMFMM",
        "west": "MFMFFMMFMM",
        "tomb": "MFMFFFMFMM",
        "haunt": "MFMFFMMFMM",
        "chalet": "MFFFFMFMFM",
    ]

    /// The free themes first, the country house then the ski chalet.
    static let all: [AlibiSkin] = [.classic, .chalet, .neon, .space, .liner, .masque, .west, .tomb, .haunt]
}

extension Floor {
    /// The same plan with the room names of `skin`; the art keeps the
    /// country-house names.
    func skinned(_ skin: AlibiSkin) -> Floor {
        guard skin != .classic else { return self }
        var floor = Floor(
            size: size, rooms: rooms, furniture: furniture, windows: windows,
            roomNames: roomNames.map { skin.rooms[$0]?.0 ?? $0 },
            roomPrepositions: zip(roomNames, roomPrepositions).map { skin.rooms[$0]?.1 ?? $1 }
        )
        floor.artRoomNames = artRoomNames
        return floor
    }
}

extension AlibiCase {
    /// The same case told in `skin`: names and room names change, nothing else.
    func skinned(_ skin: AlibiSkin) -> AlibiCase {
        guard skin != .classic else { return self }
        return AlibiCase(floor: floor.skinned(skin), names: names.map(skin.name(for:)), victim: victim, clues: clues, solution: solution)
    }
}

extension AlibiSkin {
    /// Free for everyone: the country house and the ski chalet (MZ,
    /// 2026-12-09).
    var isFree: Bool { self == .classic || self == .chalet }

    /// True when this theme can be played: a free one always, the others
    /// with the support purchase. App Store screenshot runs open every
    /// theme so the staged themed case can be captured.
    func isOpen(supporter: Bool) -> Bool {
        isFree || supporter || AlibiSkin.isScreenshotRun
    }

    static let isScreenshotRun = ProcessInfo.processInfo.arguments.contains("-ALIBIScreenshotMode")
}

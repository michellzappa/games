import GameShell
import GridKit
import SwiftUI
import UIKit

/// The pixel art baked by `scripts/alibi-bake-pixel.swift` from the Nano
/// Banana 3 sheets: 64 or 128 px tiles for walls, furniture and people,
/// and one repeat crop per floor. The cell order in each atlas is the
/// sheet order fixed by the prompts in `studio/alibi/sheets`.
/// The colours a skin draws in code, around its baked art: the wall trim
/// and frame, doors, window glass, the room plaques, shadows, floor light
/// spill, and how quiet the floors go during play.
struct AlibiChrome {
    var trim = Color(red: 0.36, green: 0.2, blue: 0.11)
    var door = Color(red: 0.45, green: 0.27, blue: 0.14)
    var doorPanel = Color(red: 0.55, green: 0.34, blue: 0.18)
    var glass = Color(red: 0.66, green: 0.85, blue: 0.94)
    var plaque = Color(red: 0.48, green: 0.29, blue: 0.16)
    /// Plaque borders, one per room in turn. With `plaqueText` nil the
    /// name takes its border colour, as a neon sign does.
    var plaqueEdges: [Color] = [AlibiInk.color]
    var plaqueText: Color? = Color(red: 0.95, green: 0.92, blue: 0.85)
    /// Floor saturation while a case is in play.
    var quietSaturation = 0.42
    /// Wall-to-floor ambient occlusion opacity, vertical floor reflections,
    /// wall cap highlight, and plaque corner rounding/glow.
    var wallShadowOpacity = 0.26
    var wallSpillColors: [Color] = []
    var wallRimColor: Color? = nil
    var plaqueRadius: CGFloat = 1.2
    var plaqueGlow = false
    var roomAccents: [String: Color] = [:]

    func plaqueAccent(for artRoom: String, fallbackIndex: Int) -> Color {
        if let specific = roomAccents[artRoom] { return specific }
        return plaqueEdges[fallbackIndex % plaqueEdges.count]
    }
}

extension AlibiSkin {
    var chrome: AlibiChrome {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        let gold = c(0.9, 0.74, 0.36)
        let warmRooms: [String: Color] = [
            "Kitchen": c(0.84, 0.48, 0.24), "Parlour": c(0.78, 0.30, 0.42), "Bedroom": c(0.36, 0.56, 0.80),
            "Study": c(0.28, 0.62, 0.64), "Pantry": c(0.58, 0.42, 0.66), "Porch": c(0.76, 0.46, 0.26),
            "Library": c(0.78, 0.62, 0.26), "Dining room": c(0.66, 0.58, 0.26), "Drawing room": c(0.72, 0.32, 0.36),
            "Conservatory": c(0.28, 0.62, 0.40), "Gallery": c(0.46, 0.52, 0.72), "Lobby": c(0.68, 0.52, 0.36),
            "Bar": c(0.72, 0.26, 0.34), "Ballroom": c(0.78, 0.42, 0.52), "Suite": c(0.80, 0.64, 0.28),
            "Spa": c(0.26, 0.62, 0.56), "Reading room": c(0.48, 0.58, 0.74), "Lounge": c(0.76, 0.44, 0.28),
            "Terrace": c(0.64, 0.46, 0.32),
        ]
        let neonRooms: [String: Color] = [
            "Kitchen": c(1.0, 0.76, 0.22), "Parlour": c(1.0, 0.30, 0.70), "Bedroom": c(0.30, 0.72, 1.0),
            "Study": c(0.18, 0.90, 1.0), "Pantry": c(0.72, 0.42, 1.0), "Porch": c(1.0, 0.48, 0.24),
            "Library": c(0.36, 0.62, 1.0), "Dining room": c(1.0, 0.86, 0.26), "Drawing room": c(1.0, 0.36, 0.60),
            "Conservatory": c(0.24, 0.88, 0.52), "Gallery": c(0.62, 0.52, 1.0), "Lobby": c(0.62, 0.90, 1.0),
            "Bar": c(1.0, 0.36, 0.42), "Ballroom": c(0.92, 0.32, 1.0), "Suite": c(1.0, 0.88, 0.40),
            "Spa": c(0.26, 0.95, 0.78), "Reading room": c(0.46, 0.82, 1.0), "Lounge": c(1.0, 0.58, 0.30),
            "Terrace": c(1.0, 0.46, 0.28),
        ]
        switch id {
        case "neon":
            return AlibiChrome(trim: c(0.11, 0.08, 0.17), door: c(0.2, 0.16, 0.28), doorPanel: c(0.3, 0.24, 0.42),
                               glass: c(0.3, 0.85, 1), plaque: c(0.06, 0.05, 0.11),
                               plaqueEdges: [c(1, 0.3, 0.7), c(0.25, 0.9, 1), c(1, 0.9, 0.25)], plaqueText: nil, quietSaturation: 0.78,
                               wallShadowOpacity: 0.40,
                               wallSpillColors: [c(1, 0.25, 0.72), c(0.2, 0.88, 1), c(1, 0.86, 0.28)],
                               wallRimColor: c(1, 0.3, 0.7), plaqueRadius: 2.0, plaqueGlow: true, roomAccents: neonRooms)
        case "space":
            return AlibiChrome(trim: c(0.3, 0.33, 0.38), door: c(0.5, 0.53, 0.58), doorPanel: c(0.72, 0.75, 0.78),
                               glass: c(0.1, 0.13, 0.3), plaque: c(0.08, 0.12, 0.18),
                               plaqueEdges: [c(0.25, 0.82, 1)], plaqueText: c(0.92, 0.96, 1.0), quietSaturation: 0.50,
                               wallShadowOpacity: 0.32, wallSpillColors: [c(0.25, 0.82, 1), c(0.65, 0.9, 1)],
                               wallRimColor: c(0.55, 0.75, 0.85), plaqueRadius: 1.8, plaqueGlow: true, roomAccents: neonRooms)
        case "liner":
            return AlibiChrome(trim: c(0.3, 0.12, 0.08), door: c(0.42, 0.18, 0.1), doorPanel: c(0.55, 0.26, 0.14),
                               glass: c(0.35, 0.6, 0.75), plaque: c(0.07, 0.19, 0.23),
                               plaqueEdges: [gold], plaqueText: c(0.97, 0.93, 0.84), quietSaturation: 0.45,
                               wallShadowOpacity: 0.32, wallSpillColors: [c(0.95, 0.78, 0.44)],
                               wallRimColor: gold, roomAccents: warmRooms)
        case "masque":
            return AlibiChrome(trim: c(0.22, 0.11, 0.08), door: c(0.35, 0.17, 0.1), doorPanel: c(0.46, 0.25, 0.12),
                               glass: c(0.14, 0.18, 0.38), plaque: c(0.18, 0.08, 0.12),
                               plaqueEdges: [gold], plaqueText: c(0.98, 0.93, 0.84), quietSaturation: 0.50,
                               wallShadowOpacity: 0.36, wallSpillColors: [c(1, 0.74, 0.34)],
                               wallRimColor: gold, plaqueRadius: 1.6, roomAccents: warmRooms)
        case "tomb":
            return AlibiChrome(trim: c(0.58, 0.43, 0.27), door: c(0.42, 0.28, 0.16), doorPanel: c(0.55, 0.38, 0.22),
                               glass: c(0.62, 0.8, 0.95), plaque: c(0.14, 0.18, 0.32),
                               plaqueEdges: [gold], plaqueText: c(0.98, 0.94, 0.85), quietSaturation: 0.45,
                               wallShadowOpacity: 0.26, wallSpillColors: [c(0.95, 0.8, 0.52)], roomAccents: warmRooms)
        case "haunt":
            return AlibiChrome(trim: c(0.17, 0.15, 0.21), door: c(0.28, 0.17, 0.12), doorPanel: c(0.37, 0.23, 0.16),
                               glass: c(0.25, 0.28, 0.45), plaque: c(0.14, 0.10, 0.20),
                               plaqueEdges: [c(0.6, 0.92, 0.72)], plaqueText: c(0.92, 0.96, 0.92), quietSaturation: 0.50,
                               wallShadowOpacity: 0.40, wallSpillColors: [c(0.45, 0.88, 0.68), c(0.45, 0.52, 0.95)],
                               wallRimColor: c(0.42, 0.45, 0.6), plaqueRadius: 1.6, plaqueGlow: true, roomAccents: neonRooms)
        case "chalet":
            return AlibiChrome(trim: c(0.48, 0.29, 0.14), glass: c(0.82, 0.9, 0.98), plaque: c(0.16, 0.11, 0.10),
                               plaqueText: c(0.98, 0.95, 0.88), quietSaturation: 0.45,
                               wallShadowOpacity: 0.26, wallSpillColors: [c(0.95, 0.78, 0.46)], plaqueRadius: 1.4, roomAccents: warmRooms)
        default:
            return AlibiChrome(plaque: c(0.18, 0.12, 0.09), wallShadowOpacity: 0.26, wallSpillColors: [c(0.95, 0.82, 0.58)], roomAccents: warmRooms)
        }
    }
}

final class AlibiPixelArt {
    /// The art of the current skin. A skin whose tiles are not in the
    /// bundle falls back to the country house.
    static var shared: AlibiPixelArt { art(for: AlibiSkin.current) }

    private static var cache: [String: AlibiPixelArt] = [:]

    static func art(for skin: AlibiSkin) -> AlibiPixelArt {
        if let art = cache[skin.id] { return art }
        var art = AlibiPixelArt(prefix: skin.assetPrefix)
        if !art.isAvailable, skin != .classic { art = AlibiPixelArt(prefix: AlibiSkin.classic.assetPrefix) }
        cache[skin.id] = art
        return art
    }

    /// Art pixels per tile: 128 px pixel art across all themes (see the bake script).
    let res: Int

    let walls: [CGImage]
    let furniture: [CGImage]
    let people: [CGImage]
    let floors: [CGImage]
    let floorAccents: [Color]

    /// Wall bands, cut once: the shared wooden cap and skirting, each
    /// room paper, and the window frame without the paper around it. Each
    /// band is the middle half of its tile, so the seams at the edges of
    /// the sheet cells never reach the board.
    let cap: CGImage?
    let skirting: CGImage?
    let papers: [CGImage]
    let window: CGImage?

    var isAvailable: Bool { walls.count == 16 && furniture.count == 16 && people.count == 16 && floors.count == 16 }

    private init(prefix: String) {
        func atlas(_ name: String) -> [CGImage] {
            guard let image = UIImage(named: name)?.cgImage else { return [] }
            let side = image.width / 4
            return (0..<16).compactMap {
                image.cropping(to: CGRect(x: ($0 % 4) * side, y: ($0 / 4) * side, width: side, height: side))
            }
        }
        walls = atlas("\(prefix)-walls")
        furniture = atlas("\(prefix)-furniture")
        people = atlas("\(prefix)-people")
        floors = (0..<16).compactMap { UIImage(named: String(format: "\(prefix)-floor-%02d", $0))?.cgImage }
        floorAccents = floors.map(Self.accentColor(of:))

        res = walls.first?.width ?? 64
        let res = Double(res)
        func band(_ tile: CGImage?, _ y0: Double, _ y1: Double) -> CGImage? {
            tile?.cropping(to: CGRect(x: res * 0.25, y: res * y0, width: res * 0.5, height: res * (y1 - y0)).integral)
        }
        let trim = walls.count == 16 ? walls[Wall.panelling.rawValue] : nil
        cap = band(trim, 0.03, 0.22)
        skirting = band(trim, 0.9, 0.99)
        papers = walls.compactMap { band($0, 0.3, 0.86) }
        window = walls.count == 16
            ? walls[Wall.creamWindow.rawValue].cropping(to: CGRect(x: res * 0.31, y: res * 0.36, width: res * 0.38, height: res * 0.4).integral)
            : nil
    }

    private static func accentColor(of tile: CGImage) -> Color {
        let side = 32
        var bytes = [UInt8](repeating: 0, count: side * side * 4)
        bytes.withUnsafeMutableBytes { buf in
            let ctx = CGContext(data: buf.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                bytesPerRow: side * 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.interpolationQuality = .medium
            ctx.draw(tile, in: CGRect(x: 0, y: 0, width: side, height: side))
        }
        var sumW = 0.0, sumR = 0.0, sumG = 0.0, sumB = 0.0
        for i in stride(from: 0, to: bytes.count, by: 4) {
            let r = Double(bytes[i]) / 255.0
            let g = Double(bytes[i + 1]) / 255.0
            let b = Double(bytes[i + 2]) / 255.0
            let hi = max(r, max(g, b)), lo = min(r, min(g, b))
            let sat = hi > 0 ? (hi - lo) / hi : 0
            let w = 0.25 + sat * 2.0
            sumW += w; sumR += r * w; sumG += g * w; sumB += b * w
        }
        let r = sumR / max(1, sumW), g = sumG / max(1, sumW), b = sumB / max(1, sumW)
        var h: CGFloat = 0, s: CGFloat = 0, br: CGFloat = 0, a: CGFloat = 0
        UIColor(red: r, green: g, blue: b, alpha: 1).getHue(&h, saturation: &s, brightness: &br, alpha: &a)
        if s < 0.08 {
            return Color(hue: h, saturation: s * 0.8, brightness: min(0.90, max(0.72, br * 1.15)))
        }
        return Color(hue: h, saturation: min(0.85, max(0.34, s * 1.45)), brightness: min(0.96, max(0.68, br * 1.28)))
    }

    enum Floor: Int {
        case checker, terracotta, oak, walnut, redCarpet, blueCarpet, greenCarpet, flagstone
        case marble, bathTiles, grass, deck, stone, ballroom, lino, brick
    }

    enum Wall: Int {
        case cream, greenDamask, redDamask, bluePlaster, floral, panelling, stone, kitchenTile
        case pink, teal, brick, plaster, creamWindow, panellingWindow, stoneWindow, plasterWindow
    }

    /// Room name to floor and wall paper. A room not listed gets oak and plaster.
    static let rooms: [String: (floor: Floor, wall: Wall)] = [
        "Kitchen": (.checker, .kitchenTile), "Parlour": (.redCarpet, .redDamask), "Bedroom": (.blueCarpet, .floral),
        "Study": (.walnut, .panelling), "Pantry": (.stone, .stone), "Porch": (.deck, .brick),
        "Library": (.oak, .panelling), "Dining room": (.terracotta, .greenDamask), "Drawing room": (.greenCarpet, .cream),
        "Conservatory": (.grass, .teal), "Gallery": (.flagstone, .bluePlaster),
        "Lobby": (.marble, .cream), "Bar": (.lino, .redDamask), "Ballroom": (.ballroom, .pink),
        "Suite": (.blueCarpet, .floral), "Spa": (.bathTiles, .teal), "Reading room": (.oak, .panelling),
        "Lounge": (.redCarpet, .greenDamask), "Terrace": (.brick, .brick),
    ]

    static func room(_ name: String) -> (floor: Floor, wall: Wall) { rooms[name] ?? (.oak, .plaster) }

    /// Sheet order of the furniture atlas; the four extra cells (clock,
    /// armchair, fireplace, lamp) have no game furniture yet.
    static func index(of kind: Furniture) -> Int {
        switch kind {
        case .table: 0
        case .bookcase: 1
        case .plant: 2
        case .piano: 3
        case .stove: 4
        case .bath: 5
        case .desk: 6
        case .chair: 7
        case .sofa: 8
        case .bed: 9
        case .rug: 10
        case .bench: 11
        }
    }

    /// The same sprite for the same name in every case: its first letter.
    static func sprite(for name: String) -> Int {
        let letter = Int(name.unicodeScalars.first?.value ?? 65) - 65
        return min(13, max(0, letter))
    }

    static let lying = 14

    /// A person's sprite as a crisp image, for the roster and the clues.
    func person(_ sprite: Int) -> Image? {
        guard people.indices.contains(sprite) else { return nil }
        return Image(decorative: people[sprite], scale: 1).interpolation(.none)
    }
}

/// A person as the board shows them: their sprite (the victim lying down),
/// or the lettered token when the plain plan is on or the art is missing.
struct PersonGlyph: View {
    let alibi: AlibiCase
    let person: Int
    var size: CGFloat = 32
    var pixel = true

    var body: some View {
        let isVictim = person == alibi.victim
        let sprite = isVictim ? AlibiPixelArt.lying : AlibiPixelArt.sprite(for: alibi.names[person])
        if pixel, AlibiPixelArt.shared.isAvailable, let image = AlibiPixelArt.shared.person(sprite) {
            image
                .resizable()
                .frame(width: size, height: size)
                .accessibilityLabel(alibi.names[person])
        } else {
            PersonToken(name: alibi.names[person], color: AlibiPalette.person(person, of: alibi.people), size: size * 0.8)
                .frame(width: size, height: size)
        }
    }
}

/// What the pixel board shows: a floor, the people on it and the marks on
/// the cells. A case in play builds one from `AlibiGame`; the title screen
/// builds a decorative one from a generated floor.
struct AlibiScene {
    struct Figure {
        let cell: Int
        let sprite: Int
        var lying = false
        var isSelected = false
        /// A clue (or the murder rule) this person breaks: a red ring.
        var isWrong = false
        /// A row or column this person shares with someone: a brass ring,
        /// with the shared line marked across the board.
        var sharesLine = false
    }

    let floor: Floor
    /// The theme to draw in. Nil draws in `AlibiSkin.current`; the theme
    /// picker sets it to show several themes at once.
    var skin: AlibiSkin?
    var figures: [Figure] = []
    var crosses: CellMask = 0
    var hintCell: Int?
    /// Cells lit in brass, for the tutorial and the explainer.
    var highlight: CellMask = 0
    /// Rows and columns two people share: a brass dashed edge on each cell.
    var sharedLines: CellMask = 0
    /// Cells ruled out for the selected person in Guided mode.
    var unavailable: CellMask = 0
    /// After the solve: everything outside `highlight` goes dark, so the
    /// victim's room is the stage.
    var spotlight = false
    /// Quiet floors while a case is in play.
    var quiet = false
    var labels = true
    /// Faint lines between cells, so rows and columns read at a glance.
    /// On everywhere a board shows, the title house included.
    var grid = true

    init(floor: Floor, figures: [Figure] = [], crosses: CellMask = 0, hintCell: Int? = nil, highlight: CellMask = 0, quiet: Bool = false, labels: Bool = true, grid: Bool = true) {
        self.grid = grid
        self.floor = floor
        self.highlight = highlight
        self.figures = figures
        self.crosses = crosses
        self.hintCell = hintCell
        self.quiet = quiet
        self.labels = labels
    }

    init(game: AlibiGame) {
        let alibi = game.alibi
        let wrong = game.cluePeople
        let sharing = game.houseRulePeople
        floor = alibi.floor
        sharedLines = game.phase == .placing ? game.sharedLines : 0
        unavailable = game.unavailableCells
        figures = (0..<alibi.people).compactMap { person in
            guard let cell = game.placement[person] else { return nil }
            let isVictim = person == alibi.victim
            return Figure(
                cell: cell,
                sprite: isVictim ? AlibiPixelArt.lying : AlibiPixelArt.sprite(for: alibi.names[person]),
                lying: isVictim,
                isSelected: game.selected == person,
                // Solved: the killer wears the red ring.
                isWrong: wrong.contains(person) || (game.phase == .solved && person == alibi.murderer),
                sharesLine: sharing.contains(person)
            )
        }
        crosses = game.crosses
        hintCell = game.hint?.showsCell == true ? game.hint?.cell : nil
        quiet = game.phase != .solved
        // Once everyone stands, the victim's room lights up: the murder
        // rule reads the killer from it.
        if game.phase != .placing {
            highlight = alibi.floor.roomMasks[alibi.floor.rooms[alibi.solution[alibi.victim]]]
            spotlight = true
        }
    }

    func figure(at cell: Int) -> Figure? { figures.first { $0.cell == cell } }

    /// A case with everyone where they were: for the tutorial and the
    /// explainer, never for a case in play.
    static func solved(_ alibi: AlibiCase, people: Bool = true, highlight: CellMask = 0) -> AlibiScene {
        let figures = people ? (0..<alibi.people).map { person in
            Figure(
                cell: alibi.solution[person],
                sprite: person == alibi.victim ? AlibiPixelArt.lying : AlibiPixelArt.sprite(for: alibi.names[person]),
                lying: person == alibi.victim
            )
        } : []
        return AlibiScene(floor: alibi.floor, figures: figures, highlight: highlight)
    }
}

/// The floor plan as top-down pixel art with depth: a back wall above the
/// top row, a short wall where a room meets another room to its north,
/// furniture and people drawn row by row so a lower sprite overlaps the one
/// above. Taps and long presses come back as cell indices, through the same
/// `GridBoardView` the plan board uses. The studio page
/// (`studio/alibi/index.html`) draws the same board in a browser.
struct AlibiPixelBoardView: View {
    let scene: AlibiScene
    var onTap: ((Int) -> Void)?
    var onLongPress: ((Int) -> Void)?
    /// The case in play, for VoiceOver's cell by cell reading.
    var game: AlibiGame?
    @AppStorage("alibiGrid") private var showGrid = true

    init(scene: AlibiScene, onTap: ((Int) -> Void)? = nil, onLongPress: ((Int) -> Void)? = nil) {
        self.scene = scene
        self.onTap = onTap
        self.onLongPress = onLongPress
    }

    init(game: AlibiGame) {
        self.init(scene: AlibiScene(game: game), onTap: { game.tap($0) }, onLongPress: { game.clear($0) })
        self.game = game
    }

    private var floor: Floor { scene.floor }
    private var skin: AlibiSkin { scene.skin ?? .current }
    private var art: AlibiPixelArt { AlibiPixelArt.art(for: skin) }

    // Layout, in units: one cell is 32 units.
    private static let cell: CGFloat = 32
    private static let side: CGFloat = 4
    private static let back: CGFloat = 32
    private static let inner: CGFloat = 14

    /// Height over width for a board of this many cells a side.
    static func aspect(size: Int) -> CGFloat {
        (back + CGFloat(size) * cell + side) / (CGFloat(size) * cell + 2 * side)
    }

    private var widthUnits: CGFloat { CGFloat(floor.size) * Self.cell + 2 * Self.side }
    private var heightUnits: CGFloat { Self.back + CGFloat(floor.size) * Self.cell + Self.side }

    var body: some View {
        GeometryReader { proxy in
            let u = min(proxy.size.width / widthUnits, proxy.size.height / heightUnits)
            let n = CGFloat(floor.size)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in draw(in: &context, u: u) }
                    .allowsHitTesting(false)
                    .frame(width: widthUnits * u, height: heightUnits * u)
                if let onTap {
                    GridBoardView(
                        columns: floor.size,
                        rows: floor.size,
                        gap: 0,
                        onTap: { onTap($0.row * floor.size + $0.column) },
                        onLongPress: { onLongPress?($0.row * floor.size + $0.column) }
                    ) { (position: GridBoardView<AnyView>.Position, _: CGFloat) -> AnyView in
                        game.map { AnyView(AlibiAccessibleCell(game: $0, cell: position.row * floor.size + position.column)) } ?? AnyView(Color.clear)
                    }
                    .frame(width: n * Self.cell * u, height: n * Self.cell * u)
                    .offset(x: Self.side * u, y: Self.back * u)
                }
            }
            .frame(width: widthUnits * u, height: heightUnits * u)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(widthUnits / heightUnits, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Floor plan")
    }

    // MARK: Drawing

    private func draw(in g: inout GraphicsContext, u: CGFloat) {
        let n = floor.size
        let cell = Self.cell, side = Self.side, back = Self.back, inner = Self.inner
        let pixel = u * cell / CGFloat(art.res)   // points per art pixel
        func X(_ c: Int) -> CGFloat { side + CGFloat(c % n) * cell }
        func Y(_ c: Int) -> CGFloat { back + CGFloat(c / n) * cell }
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x * u, y: y * u, width: w * u, height: h * u)
        }
        func image(_ cg: CGImage) -> Image { Image(decorative: cg, scale: 1).interpolation(.none) }
        func roomArt(_ c: Int) -> (floor: AlibiPixelArt.Floor, wall: AlibiPixelArt.Wall) {
            AlibiPixelArt.room(floor.artRoomNames[floor.rooms[c]])
        }
        let chrome = skin.chrome
        let trimColour = chrome.trim

        // Floors: each floor repeats its own period, anchored to the board,
        // so a room reads as one surface instead of a stamp per cell.
        // While the case is in play the floors are quiet (less colour and
        // contrast), so crosses and people are the loudest thing on the board.
        g.drawLayer { layer in
            if scene.quiet {
                layer.addFilter(.saturation(chrome.quietSaturation))
                layer.addFilter(.contrast(0.76))
                layer.addFilter(.brightness(0.03))
            }
            for c in 0..<(n * n) {
                let tile = art.floors[roomArt(c).floor.rawValue]
                layer.fill(Path(rect(X(c), Y(c), cell, cell)),
                           with: .tiledImage(image(tile), origin: .zero, sourceRect: CGRect(x: 0, y: 0, width: 1, height: 1), scale: pixel))
            }
        }

        // The grid: a seam between cells, on the floor and under walls and
        // sprites. A dark line with a light line beside it, so it reads on
        // pale checker and dark stone alike. At least 1.5 pt each, so it
        // shows on the small tutorial boards too.
        if scene.grid && showGrid {
            let w = max(1.5, pixel * 1.5) / u
            var dark = Path(), light = Path()
            for i in 1..<n {
                let t = CGFloat(i) * cell
                dark.addRect(rect(side + t - w, back, w, CGFloat(n) * cell))
                dark.addRect(rect(side, back + t - w, CGFloat(n) * cell, w))
                light.addRect(rect(side + t, back, w, CGFloat(n) * cell))
                light.addRect(rect(side, back + t, CGFloat(n) * cell, w))
            }
            g.fill(dark, with: .color(AlibiInk.color.opacity(0.5)))
            g.fill(light, with: .color(Color(red: 0.95, green: 0.92, blue: 0.85).opacity(0.35)))
        }

        let half = inner / 2
        // Wall-to-floor ambient occlusion and subtle vertical floor reflections (back & outer walls).
        let ao = chrome.wallShadowOpacity
        func drawHorizontalShadow(x: CGFloat, y: CGFloat, w: CGFloat) {
            g.fill(Path(rect(x, y, w, 3)), with: .color(.black.opacity(ao * 0.68)))
            g.fill(Path(rect(x, y + 3, w, 3)), with: .color(.black.opacity(ao * 0.36)))
            g.fill(Path(rect(x, y + 6, w, 3)), with: .color(.black.opacity(ao * 0.14)))
        }
        drawHorizontalShadow(x: side, y: back, w: CGFloat(n) * cell)
        let boardH = CGFloat(n) * cell
        g.fill(Path(rect(side, back, 2.5, boardH)), with: .color(.black.opacity(ao * 0.42)))
        g.fill(Path(rect(side + 2.5, back, 2.5, boardH)), with: .color(.black.opacity(ao * 0.16)))
        g.fill(Path(rect(side + CGFloat(n) * cell - 2.5, back, 2.5, boardH)), with: .color(.black.opacity(ao * 0.42)))
        g.fill(Path(rect(side + CGFloat(n) * cell - 5.0, back, 2.5, boardH)), with: .color(.black.opacity(ao * 0.16)))
        g.fill(Path(rect(side, back + boardH - 4, CGFloat(n) * cell, 4)), with: .color(.black.opacity(ao * 0.34)))
        for c in 0..<(n * n) where c % n > 0 && floor.rooms[c] != floor.rooms[c - 1] {
            g.fill(Path(rect(X(c) - 3.5, Y(c), 2, cell)), with: .color(.black.opacity(ao * 0.24)))
            g.fill(Path(rect(X(c) + 1.5, Y(c), 2.5, cell)), with: .color(.black.opacity(ao * 0.34)))
        }
        func drawSpill(x: CGFloat, y: CGFloat, w: CGFloat, color: Color, strength: Double) {
            g.fill(Path(rect(x, y, w, 4)), with: .color(color.opacity(0.16 * strength)))
            g.fill(Path(rect(x, y + 4, w, 5)), with: .color(color.opacity(0.09 * strength)))
            g.fill(Path(rect(x, y + 9, w, 5)), with: .color(color.opacity(0.03 * strength)))
        }
        if !chrome.wallSpillColors.isEmpty {
            for col in 0..<n {
                let colColor = chrome.wallSpillColors[(col + floor.rooms[col]) % chrome.wallSpillColors.count]
                let winBoost = floor.windows.contains(cell: col) ? 1.35 : 0.85
                drawSpill(x: X(col) + cell * 0.22, y: back, w: cell * 0.56, color: colColor, strength: winBoost)
            }
        }

        // A wall face: shared cap, the room's paper, shared skirting, each
        // band repeated every half cell and clipped to the run.
        func band(_ cg: CGImage?, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            guard let cg else { return }
            var clipped = g
            clipped.clip(to: Path(rect(x, y, w, h)))
            var dx: CGFloat = 0
            while dx < w {
                clipped.draw(image(cg), in: rect(x + dx, y, cell / 2, h))
                dx += cell / 2
            }
        }
        func wallRun(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ wall: AlibiPixelArt.Wall) {
            band(art.cap, x, y, w, 7)
            band(art.papers.indices.contains(wall.rawValue) ? art.papers[wall.rawValue] : nil, x, y + 7, w, h - 10)
            band(art.skirting, x, y + h - 3, w, 3)
            if let rim = chrome.wallRimColor {
                g.fill(Path(rect(x, y, w, 1)), with: .color(rim.opacity(0.65)))
            }
        }
        /// Consecutive cells of one room, left to right.
        func runs(_ cells: [Int]) -> [[Int]] {
            var out: [[Int]] = []
            for c in cells {
                if let last = out.last?.last, floor.rooms[last] == floor.rooms[c], last + 1 == c {
                    out[out.count - 1].append(c)
                } else {
                    out.append([c])
                }
            }
            return out
        }

        // Back wall: one run per room, a joined post where rooms meet, windows on top.
        for run in runs(Array(0..<n)) {
            wallRun(X(run[0]), 0, CGFloat(run.count) * cell, back, roomArt(run[0]).wall)
            if run[0] > 0 {
                let px = X(run[0]) - side / 2
                g.fill(Path(rect(px, 0, side, back + 1.5)), with: .color(trimColour))
                g.fill(Path(rect(px, 0, 0.6, back + 1.5)), with: .color(AlibiInk.color.opacity(0.45)))
                g.fill(Path(rect(px + side - 0.6, 0, 0.6, back + 1.5)), with: .color(AlibiInk.color.opacity(0.45)))
                g.fill(Path(rect(px + 0.6, 0, 0.7, back + 1.5)), with: .color(.white.opacity(0.10)))
            }
        }
        if let window = art.window {
            let w = cell * 0.38
            for col in 0..<n where floor.windows.contains(cell: col) {
                g.draw(image(window), in: rect(X(col) + (cell - w) / 2, 11, w, min(back - 14, w * 0.4 / 0.38)))
            }
        }

        let doors = Self.doors(in: floor)
        let brass = GameAccent.third.color
        let wrongColour = GameAccent.danger.color

        // Row-by-row painter's order: each interior north wall spans Y(c) - half
        // across the seam above row r, tucked cleanly in front of row r - 1's
        // sprites while row r's sprites draw in front of the wall.
        for r in 0..<n {
            if r > 0 {
                let cells = (0..<n).map { r * n + $0 }.filter { floor.rooms[$0] != floor.rooms[$0 - n] }
                for run in runs(cells) {
                    wallRun(X(run[0]), Y(run[0]) - half, CGFloat(run.count) * cell, inner, roomArt(run[0]).wall)
                }
                for c in cells {
                    if doors.contains(c) {
                        let dx = X(c) + cell / 2 - 6
                        let dy = Y(c) - half
                        g.fill(Path(rect(dx - 0.5, dy + inner, 13, 1.5)), with: .color(.black.opacity(0.22)))
                        g.fill(Path(rect(dx - 1, dy + 1.5, 14, inner - 1.5)), with: .color(AlibiInk.color))
                        g.fill(Path(rect(dx, dy + 2, 12, inner - 2)), with: .color(trimColour))
                        g.fill(Path(rect(dx, dy + 2, 12, 0.7)), with: .color(.white.opacity(0.16)))
                        g.fill(Path(rect(dx + 1.25, dy + 3.25, 9.5, inner - 3.25)), with: .color(chrome.door))
                        g.fill(Path(rect(dx + 1.25, dy + 3.25, 0.7, inner - 3.25)), with: .color(.white.opacity(0.12)))
                        g.fill(Path(rect(dx + 10.05, dy + 3.25, 0.7, inner - 3.25)), with: .color(.black.opacity(0.18)))
                        for (py, ph) in [(4.4, 3.1), (8.4, 3.6)] as [(CGFloat, CGFloat)] {
                            g.fill(Path(rect(dx + 2.5, dy + py, 7, ph)), with: .color(chrome.doorPanel))
                            g.fill(Path(rect(dx + 2.5, dy + py, 7, 0.5)), with: .color(.black.opacity(0.24)))
                            g.fill(Path(rect(dx + 2.5, dy + py + ph - 0.5, 7, 0.5)), with: .color(.white.opacity(0.12)))
                        }
                        g.fill(Path(rect(dx + 8.5, dy + 7.9, 1.3, 1.3)), with: .color(GameAccent.third.color))
                        g.fill(Path(rect(dx + 8.5, dy + 9.2, 1.3, 0.45)), with: .color(.black.opacity(0.35)))
                    }
                    drawHorizontalShadow(x: X(c), y: Y(c) + inner - half, w: cell)
                    if !chrome.wallSpillColors.isEmpty {
                        let spillColor = chrome.wallSpillColors[(c + floor.rooms[c]) % chrome.wallSpillColors.count]
                        drawSpill(x: X(c) + cell * 0.24, y: Y(c) + inner - half, w: cell * 0.52, color: spillColor, strength: 0.72)
                    }
                }
            }

            for col in 0..<n {
                let c = r * n + col
                if scene.unavailable.contains(cell: c) && !scene.sharedLines.contains(cell: c) {
                    g.fill(Path(rect(X(c), Y(c), cell, cell)), with: .color(AlibiInk.color.opacity(0.42)))
                }
                if scene.sharedLines.contains(cell: c) {
                    g.fill(Path(rect(X(c), Y(c), cell, cell)), with: .color(brass.opacity(0.16)))
                    g.stroke(Path(rect(X(c) + 2, Y(c) + 2, cell - 4, cell - 4)), with: .color(brass.opacity(0.8)),
                             style: StrokeStyle(lineWidth: 1.2 * u, dash: [3 * u, 2 * u]))
                }
                if let kind = floor.furniture[c] {
                    if kind.blocks {
                        if scene.grid {
                            var hatch = Path()
                            let x0 = X(c) + 1, y0 = Y(c) + 1, side = cell - 2
                            for k in stride(from: CGFloat(-side), through: side, by: 5) {
                                let a = CGPoint(x: x0 + max(0, k), y: y0 + max(0, -k))
                                let b = CGPoint(x: x0 + min(side, side + k), y: y0 + min(side, side - k))
                                hatch.move(to: CGPoint(x: a.x * u, y: a.y * u))
                                hatch.addLine(to: CGPoint(x: b.x * u, y: b.y * u))
                            }
                            g.fill(Path(rect(x0, y0, side, side)), with: .color(AlibiInk.color.opacity(0.12)))
                            g.stroke(hatch, with: .color(AlibiInk.color.opacity(0.35)), lineWidth: 1.2 * u)
                        }
                        g.fill(Path(ellipseIn: rect(X(c) + 3.5, Y(c) + cell - 6.8, cell - 7, 4.5)), with: .color(.black.opacity(0.07)))
                        g.fill(Path(ellipseIn: rect(X(c) + 5, Y(c) + cell - 6.3, cell - 10, 3.2)), with: .color(.black.opacity(0.15)))
                        g.draw(image(art.furniture[AlibiPixelArt.index(of: kind)]), in: rect(X(c), Y(c) - 1.5, cell, cell))
                    } else {
                        if kind != .rug {
                            g.fill(Path(ellipseIn: rect(X(c) + 5.5, Y(c) + cell - 6.5, cell - 11, 3.2)), with: .color(.black.opacity(0.10)))
                        }
                        g.draw(image(art.furniture[AlibiPixelArt.index(of: kind)]), in: rect(X(c), Y(c), cell, cell))
                    }
                }
                if scene.crosses.contains(cell: c) {
                    var x = Path()
                    x.move(to: CGPoint(x: (X(c) + 11) * u, y: (Y(c) + 11) * u))
                    x.addLine(to: CGPoint(x: (X(c) + 21) * u, y: (Y(c) + 21) * u))
                    x.move(to: CGPoint(x: (X(c) + 21) * u, y: (Y(c) + 11) * u))
                    x.addLine(to: CGPoint(x: (X(c) + 11) * u, y: (Y(c) + 21) * u))
                    g.stroke(x, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 3.2 * u, lineCap: .square))
                    g.stroke(x, with: .color(AlibiInk.color.opacity(0.75)), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .square))
                }
                if let figure = scene.figure(at: c) {
                    if figure.isSelected {
                        var marks = Path()
                        let a: CGFloat = 2, b: CGFloat = 8, x0 = X(c) + a, y0 = Y(c) + a, x1 = X(c) + cell - a, y1 = Y(c) + cell - a
                        for (x, y, dx, dy) in [(x0, y0, 1.0, 1.0), (x1, y0, -1.0, 1.0), (x0, y1, 1.0, -1.0), (x1, y1, -1.0, -1.0)] {
                            marks.move(to: CGPoint(x: x * u, y: (y + dy * b) * u))
                            marks.addLine(to: CGPoint(x: x * u, y: y * u))
                            marks.addLine(to: CGPoint(x: (x + dx * b) * u, y: y * u))
                        }
                        g.stroke(marks, with: .color(AlibiInk.color), style: StrokeStyle(lineWidth: 3.5 * u, lineCap: .square))
                        g.stroke(marks, with: .color(brass), style: StrokeStyle(lineWidth: 1.8 * u, lineCap: .square))
                    }
                    let ground = rect(X(c) + cell / 2 - 10, Y(c) + cell - 8.5, 20, 7)
                    if figure.isWrong {
                        g.fill(Path(ellipseIn: ground), with: .color(wrongColour.opacity(0.45)))
                        g.stroke(Path(ellipseIn: ground), with: .color(wrongColour), lineWidth: 1.2 * u)
                    } else if figure.sharesLine {
                        g.fill(Path(ellipseIn: ground), with: .color(brass.opacity(0.4)))
                        g.stroke(Path(ellipseIn: ground), with: .color(brass), lineWidth: 1.2 * u)
                    } else if figure.lying {
                        g.fill(Path(ellipseIn: rect(X(c) + 6, Y(c) + cell - 8.5, cell - 12, 5)), with: .color(.black.opacity(0.10)))
                    } else {
                        let sy = Y(c) + cell - (figure.isSelected ? 12.2 : 9.2)
                        g.fill(Path(ellipseIn: rect(X(c) + cell / 2 - 8, sy - 0.5, 16, 4.0)), with: .color(.black.opacity(0.07)))
                        g.fill(Path(ellipseIn: rect(X(c) + cell / 2 - 6.25, sy, 12.5, 2.8)), with: .color(.black.opacity(0.16)))
                    }
                    let lift: CGFloat = figure.lying ? 1 : (figure.isSelected ? 11 : 8)
                    g.draw(image(art.people[figure.sprite]), in: rect(X(c), Y(c) - lift, cell, cell))
                }
            }
        }

        // Walls between rooms side by side, and seamless outer frame.
        let width = CGFloat(n) * cell + 2 * side, height = back + CGFloat(n) * cell + side
        for c in 0..<(n * n) where c % n > 0 && floor.rooms[c] != floor.rooms[c - 1] {
            let px = X(c) - side / 2
            let py = max(back, Y(c) - half)
            let ph = min(Y(c) + cell, height - side) - py
            g.fill(Path(rect(px, py, side, ph)), with: .color(trimColour))
            g.fill(Path(rect(px, py, 0.6, ph)), with: .color(AlibiInk.color.opacity(0.45)))
            g.fill(Path(rect(px + side - 0.6, py, 0.6, ph)), with: .color(AlibiInk.color.opacity(0.45)))
            g.fill(Path(rect(px + 0.6, py, 0.7, ph)), with: .color(.white.opacity(0.10)))
        }
        g.fill(Path(rect(0, 0, side, height)), with: .color(trimColour))
        g.fill(Path(rect(width - side, 0, side, height)), with: .color(trimColour))
        g.fill(Path(rect(0, height - side, width, side)), with: .color(trimColour))
        g.fill(Path(rect(0, 0, width, 2)), with: .color(trimColour))
        g.fill(Path(rect(0.8, 0.8, width - 1.6, 0.7)), with: .color(.white.opacity(0.12)))
        g.fill(Path(rect(0.8, 0.8, 0.7, height - 1.6)), with: .color(.white.opacity(0.12)))
        g.stroke(Path(rect(0.4, 0.4, width - 0.8, height - 0.8)), with: .color(AlibiInk.color.opacity(0.55)), lineWidth: 0.8 * u)

        if scene.spotlight {
            for c in 0..<(n * n) where !scene.highlight.contains(cell: c) {
                g.fill(Path(rect(X(c), Y(c) - 10, cell, cell + 10)), with: .color(.black.opacity(0.5)))
            }
        }
        for c in 0..<(n * n) where scene.highlight.contains(cell: c) {
            g.fill(Path(rect(X(c) + 1, Y(c) + 1, cell - 2, cell - 2)), with: .color(brass.opacity(0.32)))
            g.stroke(Path(rect(X(c) + 1.5, Y(c) + 1.5, cell - 3, cell - 3)), with: .color(brass), lineWidth: 1.5 * u)
        }

        // Room names, after the sprites, pinned to the room's top-left
        // corner on its north wall, off the floor. The corner depends on the
        // plan only, so a label never moves with the solution; a label over
        // a person fades.
        if scene.labels {
            for spot in labelSpots(u: u, in: g) {
                var covered = false
                if spot.row >= 0 {
                    for col in 0..<n {
                        let x = X(col)
                        guard x + cell > spot.x, x < spot.x + spot.w else { continue }
                        if scene.figure(at: spot.row * n + col) != nil { covered = true }
                    }
                }
                var plaque = g
                plaque.opacity = covered ? 0.35 : 1
                let edgeColor = spot.accent
                let radius = chrome.plaqueRadius * u
                let box = Path(roundedRect: rect(spot.x, spot.y, spot.w, 6.8), cornerRadius: radius)
                let glowBox = Path(roundedRect: rect(spot.x - 0.4, spot.y - 0.4, spot.w + 0.8, 7.6), cornerRadius: radius + 0.6 * u)
                plaque.stroke(glowBox, with: .color(edgeColor.opacity(chrome.plaqueGlow ? 0.36 : 0.24)), lineWidth: 2.0 * u)
                plaque.fill(box, with: .color(chrome.plaque.opacity(0.92)))
                plaque.stroke(box, with: .color(edgeColor), lineWidth: 1.0 * u)
                plaque.draw(spot.text, at: CGPoint(x: (spot.x + 2.25) * u, y: (spot.y + 3.4) * u), anchor: .leading)
            }
        }

        if let c = scene.hintCell {
            g.stroke(Path(rect(X(c) + 1.5, Y(c) + 1.5, cell - 3, cell - 3)), with: .color(brass), lineWidth: 2.5 * u)
        }
    }

    /// Where the doors go: one per pair of rooms touching north-south, chosen
    /// from the plan alone. A door with free floor on both sides is preferred
    /// to one beside blocking furniture; of those, the middle one. Doors are
    /// decoration: no rule or clue reads them. The studio's `doorsOf` keeps
    /// the same rule.
    static func doors(in floor: Floor) -> Set<Int> {
        let n = floor.size
        func free(_ c: Int) -> Bool { floor.furniture[c]?.blocks != true }
        var faces: [Int: [Int]] = [:]
        for c in n..<(n * n) where floor.rooms[c] != floor.rooms[c - n] {
            faces[pairKey(floor.rooms[c], floor.rooms[c - n]), default: []].append(c)
        }
        var out: Set<Int> = []
        for key in faces.keys.sorted() {
            let f = faces[key] ?? []
            let clearF = f.filter { free($0) && free($0 - n) }
            if !clearF.isEmpty { out.insert(clearF[clearF.count / 2]) }
            else if !f.isEmpty { out.insert(f[f.count / 2]) }
        }
        return out
    }

    private static func pairKey(_ a: Int, _ b: Int) -> Int { min(a, b) * 64 + max(a, b) }

    private struct LabelSpot {
        let text: GraphicsContext.ResolvedText
        let accent: Color
        let x: CGFloat, y: CGFloat, w: CGFloat
        /// The board row whose people the plaque can cover, or -1 for none.
        let row: Int
    }

    /// Each room's name sits at a corner of the room, a little outside its
    /// floor: top left first, then top right, bottom left, bottom right,
    /// whichever does not touch a name already placed. At the top the plaque
    /// rides the wall cap (the back wall's top trim in the first row); at the
    /// bottom it straddles the wall or the outer wall below the room. The
    /// corners depend on the plan only, so a label never moves with the
    /// solution. The studio's `labelSpots` keeps the same rule.
    private func labelSpots(u: CGFloat, in g: GraphicsContext) -> [LabelSpot] {
        let n = floor.size
        let cell = Self.cell, side = Self.side, back = Self.back
        let right = CGFloat(n) * cell + 2 * side
        var placed: [CGRect] = []
        let chrome = skin.chrome
        return Array(Set(floor.rooms)).sorted().enumerated().compactMap { index, room in
            let cells = (0..<(n * n)).filter { floor.rooms[$0] == room }
            guard let first = cells.first, let last = cells.last else { return nil }
            let floorIdx = AlibiPixelArt.room(floor.artRoomNames[room]).floor.rawValue
            let accent = art.floorAccents.indices.contains(floorIdx)
                ? art.floorAccents[floorIdx]
                : chrome.plaqueAccent(for: floor.artRoomNames[room], fallbackIndex: index)
            let text = g.resolve(
                Text(floor.roomNames[room].uppercased())
                    .font(.system(size: 4.8 * u, weight: .heavy, design: .monospaced))
                    .foregroundStyle(chrome.plaqueText ?? accent)
            )
            let w = ceil(text.measure(in: CGSize(width: 1000, height: 1000)).width / u) + 4.5
            let top = first / n, bottom = last / n
            let topRow = cells.filter { $0 / n == top }, bottomRow = cells.filter { $0 / n == bottom }
            func left(_ c: Int) -> CGFloat { side + CGFloat(c % n) * cell - 1 }
            func rightEdge(_ c: Int) -> CGFloat { side + CGFloat(c % n + 1) * cell + 1 - w }
            let topY = top == 0 ? 1.5 : back + CGFloat(top) * cell - 8.5
            let bottomY = back + CGFloat(bottom + 1) * cell - 5.8
            // The row whose people a plaque can cover: the row it sits on, or
            // the row below for a plaque on the bottom edge.
            let topCover = top == 0 ? -1 : top
            let bottomCover = bottom + 1 < n ? bottom + 1 : -1
            let corners: [(x: CGFloat, y: CGFloat, row: Int)] = [
                (left(topRow[0]), topY, topCover),
                (rightEdge(topRow[topRow.count - 1]), topY, topCover),
                (left(bottomRow[0]), bottomY, bottomCover),
                (rightEdge(bottomRow[bottomRow.count - 1]), bottomY, bottomCover),
            ].map { (min(max(1, $0.0), right - w - 1), $0.1, $0.2) }
            func frame(_ spot: (x: CGFloat, y: CGFloat, row: Int)) -> CGRect {
                CGRect(x: spot.x - 1.5, y: spot.y - 1.5, width: w + 3, height: 9.5)
            }
            let spot = corners.first { corner in !placed.contains { $0.intersects(frame(corner)) } } ?? corners[0]
            placed.append(frame(spot))
            return LabelSpot(text: text, accent: accent, x: spot.x, y: spot.y, w: w, row: spot.row)
        }
    }
}

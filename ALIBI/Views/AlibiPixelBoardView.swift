import GameShell
import GridKit
import SwiftUI
import UIKit

/// The pixel art baked by `scripts/alibi-bake-pixel.swift` from the Codex
/// sheets: 64 px tiles for walls, furniture and people, and one repeat crop
/// per floor. The cell order in each atlas is the sheet order fixed by the
/// prompts in `studio/alibi/sheets`.
final class AlibiPixelArt {
    static let shared = AlibiPixelArt()

    /// Art pixels per tile.
    static let res = 64

    let walls: [CGImage]
    let furniture: [CGImage]
    let people: [CGImage]
    let floors: [CGImage]

    /// Wall bands, cut once: the shared wooden cap and skirting, each
    /// room paper, and the window frame without the paper around it. Each
    /// band is the middle half of its tile, so the seams at the edges of
    /// the sheet cells never reach the board.
    let cap: CGImage?
    let skirting: CGImage?
    let papers: [CGImage]
    let window: CGImage?

    var isAvailable: Bool { walls.count == 16 && furniture.count == 16 && people.count == 16 && floors.count == 16 }

    private init() {
        func atlas(_ name: String) -> [CGImage] {
            guard let image = UIImage(named: name)?.cgImage else { return [] }
            let side = image.width / 4
            return (0..<16).compactMap {
                image.cropping(to: CGRect(x: ($0 % 4) * side, y: ($0 / 4) * side, width: side, height: side))
            }
        }
        walls = atlas("alibi-walls")
        furniture = atlas("alibi-furniture")
        people = atlas("alibi-people")
        floors = (0..<16).compactMap { UIImage(named: String(format: "alibi-floor-%02d", $0))?.cgImage }

        let res = Double(Self.res)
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
        "Library": (.greenCarpet, .panelling), "Dining room": (.oak, .greenDamask), "Drawing room": (.redCarpet, .cream),
        "Conservatory": (.flagstone, .teal), "Gallery": (.ballroom, .bluePlaster),
        "Lobby": (.marble, .cream), "Bar": (.walnut, .redDamask), "Ballroom": (.ballroom, .pink),
        "Suite": (.blueCarpet, .floral), "Spa": (.bathTiles, .teal), "Reading room": (.greenCarpet, .panelling),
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
}

/// The floor plan as top-down pixel art with depth: a back wall above the
/// top row, a short wall where a room meets another room to its north,
/// furniture and people drawn row by row so a lower sprite overlaps the one
/// above. Taps and long presses come back as cell indices, through the same
/// `GridBoardView` the plan board uses. The studio page
/// (`studio/alibi/index.html`) draws the same board in a browser.
struct AlibiPixelBoardView: View {
    let game: AlibiGame

    private var floor: Floor { game.alibi.floor }
    private var art: AlibiPixelArt { .shared }

    // Layout, in units: one cell is 32 units.
    private static let cell: CGFloat = 32
    private static let side: CGFloat = 4
    private static let back: CGFloat = 32
    private static let inner: CGFloat = 14

    private var widthUnits: CGFloat { CGFloat(floor.size) * Self.cell + 2 * Self.side }
    private var heightUnits: CGFloat { Self.back + CGFloat(floor.size) * Self.cell + Self.side }

    var body: some View {
        GeometryReader { proxy in
            let u = min(proxy.size.width / widthUnits, proxy.size.height / heightUnits)
            let n = CGFloat(floor.size)
            ZStack(alignment: .topLeading) {
                canvas(u: u)
                    .frame(width: widthUnits * u, height: heightUnits * u)
                GridBoardView(
                    columns: floor.size,
                    rows: floor.size,
                    gap: 0,
                    onTap: { game.tap($0.row * floor.size + $0.column) },
                    onLongPress: { game.clear($0.row * floor.size + $0.column) }
                ) { (_: GridBoardView<Color>.Position, _: CGFloat) -> Color in
                    Color.clear
                }
                .frame(width: n * Self.cell * u, height: n * Self.cell * u)
                .offset(x: Self.side * u, y: Self.back * u)
            }
            .frame(width: widthUnits * u, height: heightUnits * u)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(widthUnits / heightUnits, contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Floor plan")
    }

    private func canvas(u: CGFloat) -> some View {
        let people = game.alibi.people
        return Canvas { context, _ in
            draw(in: &context, u: u)
        } symbols: {
            ForEach(0..<people, id: \.self) { person in
                PersonToken(
                    name: game.alibi.names[person],
                    color: AlibiPalette.person(person, of: people),
                    size: 9 * u,
                    isSelected: game.selected == person,
                    isConflict: game.conflictPeople.contains(person)
                )
                .tag(person)
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: Drawing

    private func draw(in g: inout GraphicsContext, u: CGFloat) {
        let n = floor.size
        let cell = Self.cell, side = Self.side, back = Self.back, inner = Self.inner
        let pixel = u * cell / CGFloat(AlibiPixelArt.res)   // points per art pixel
        func X(_ c: Int) -> CGFloat { side + CGFloat(c % n) * cell }
        func Y(_ c: Int) -> CGFloat { back + CGFloat(c / n) * cell }
        func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            CGRect(x: x * u, y: y * u, width: w * u, height: h * u)
        }
        func image(_ cg: CGImage) -> Image { Image(decorative: cg, scale: 1).interpolation(.none) }
        func roomArt(_ c: Int) -> (floor: AlibiPixelArt.Floor, wall: AlibiPixelArt.Wall) {
            AlibiPixelArt.room(floor.roomNames[floor.rooms[c]])
        }
        let trimColour = Color(red: 0.36, green: 0.2, blue: 0.11)

        // Floors: each floor repeats its own period, anchored to the board,
        // so a room reads as one surface instead of a stamp per cell.
        for c in 0..<(n * n) {
            let tile = art.floors[roomArt(c).floor.rawValue]
            g.fill(Path(rect(X(c), Y(c), cell, cell)),
                   with: .tiledImage(image(tile), origin: .zero, sourceRect: CGRect(x: 0, y: 0, width: 1, height: 1), scale: pixel))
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

        // Back wall: one run per room, a post where rooms meet, windows on top.
        for run in runs(Array(0..<n)) {
            wallRun(X(run[0]), 0, CGFloat(run.count) * cell, back, roomArt(run[0]).wall)
            if run[0] > 0 { g.fill(Path(rect(X(run[0]) - side / 2, 0, side, back)), with: .color(trimColour)) }
        }
        if let window = art.window {
            let w = cell * 0.38
            for col in 0..<n where floor.windows.contains(cell: col) {
                g.draw(image(window), in: rect(X(col) + (cell - w) / 2, 9, w, min(back - 12, w * 0.4 / 0.38)))
            }
        }

        // Interior walls where a room meets another room to its north.
        for r in 1..<n {
            let cells = (0..<n).map { r * n + $0 }.filter { floor.rooms[$0] != floor.rooms[$0 - n] }
            for run in runs(cells) {
                wallRun(X(run[0]), Y(run[0]), CGFloat(run.count) * cell, inner, roomArt(run[0]).wall)
            }
        }

        // Walls between rooms side by side, and the outer walls.
        for c in 0..<(n * n) where c % n > 0 && floor.rooms[c] != floor.rooms[c - 1] {
            g.fill(Path(rect(X(c) - side / 2, Y(c), side, cell + 2)), with: .color(trimColour))
        }
        let width = CGFloat(n) * cell + 2 * side, height = back + CGFloat(n) * cell + side
        g.fill(Path(rect(0, back - 6, side, CGFloat(n) * cell + 6 + side)), with: .color(trimColour))
        g.fill(Path(rect(width - side, back - 6, side, CGFloat(n) * cell + 6 + side)), with: .color(trimColour))
        g.fill(Path(rect(0, height - side, width, side)), with: .color(trimColour))
        let glass = Color(red: 0.66, green: 0.85, blue: 0.94)
        for c in 0..<(n * n) where floor.windows.contains(cell: c) {
            let r = c / n, col = c % n
            if col == 0 { g.fill(Path(rect(1, Y(c) + 8, side - 2, cell - 16)), with: .color(glass)) }
            if col == n - 1 { g.fill(Path(rect(width - side + 1, Y(c) + 8, side - 2, cell - 16)), with: .color(glass)) }
            if r == n - 1 { g.fill(Path(rect(X(c) + 8, height - side + 1, cell - 16, side - 2)), with: .color(glass)) }
        }

        // Room names, before the sprites: on a plaque on the room's north
        // wall, else on an empty stretch of floor. Only furniture counts as
        // in the way; the solution must not move a label.
        for spot in labelSpots(u: u, in: g) {
            g.fill(Path(rect(spot.x - 1, spot.y - 1, spot.w + 2, 10)), with: .color(Color(red: 0.23, green: 0.14, blue: 0.09)))
            g.fill(Path(rect(spot.x, spot.y, spot.w, 8)), with: .color(Color(red: 0.48, green: 0.29, blue: 0.16)))
            g.draw(spot.text, at: CGPoint(x: (spot.x + 3) * u, y: (spot.y + 4) * u), anchor: .leading)
        }

        // Sprites, row by row, so a lower sprite overlaps the one above.
        for c in 0..<(n * n) {
            if let kind = floor.furniture[c] {
                if kind == .rug {
                    drawRug(in: &g, x: X(c) + 2, y: Y(c) + 5, u: u)
                } else {
                    g.draw(image(art.furniture[AlibiPixelArt.index(of: kind)]), in: rect(X(c), Y(c) - 3, cell, cell))
                }
            }
            if game.crosses.contains(cell: c) {
                var x = Path()
                x.move(to: CGPoint(x: (X(c) + 11) * u, y: (Y(c) + 11) * u))
                x.addLine(to: CGPoint(x: (X(c) + 21) * u, y: (Y(c) + 21) * u))
                x.move(to: CGPoint(x: (X(c) + 21) * u, y: (Y(c) + 11) * u))
                x.addLine(to: CGPoint(x: (X(c) + 11) * u, y: (Y(c) + 21) * u))
                g.stroke(x, with: .color(.white.opacity(0.85)), style: StrokeStyle(lineWidth: 3.2 * u, lineCap: .round))
                g.stroke(x, with: .color(.black.opacity(0.7)), style: StrokeStyle(lineWidth: 1.6 * u, lineCap: .round))
            }
            if let person = game.occupant(of: c) {
                let isVictim = person == game.alibi.victim
                if !isVictim {
                    g.fill(Path(ellipseIn: rect(X(c) + cell / 2 - 9, Y(c) + cell - 8, 18, 6)), with: .color(.black.opacity(0.28)))
                }
                let sprite = isVictim ? AlibiPixelArt.lying : AlibiPixelArt.sprite(for: game.alibi.names[person])
                g.draw(image(art.people[sprite]), in: rect(X(c), Y(c) - (isVictim ? 0 : 8), cell, cell))
                if let token = g.resolveSymbol(id: person) {
                    g.draw(token, at: CGPoint(x: (X(c) + cell - 5) * u, y: (Y(c) + cell - 5) * u))
                }
            }
        }

        if game.hint?.showsCell == true, let c = game.hint?.cell {
            g.stroke(Path(roundedRect: rect(X(c) + 1.5, Y(c) + 1.5, cell - 3, cell - 3), cornerRadius: 3 * u),
                     with: .color(GameAccent.third.color), lineWidth: 2.5 * u)
        }
    }

    /// A flat runner drawn on a one-unit grid: fringe, dark border, cream
    /// band, red field with a small diamond. The sheet's round rug read as a
    /// pizza from above.
    private func drawRug(in g: inout GraphicsContext, x: CGFloat, y: CGFloat, u: CGFloat) {
        let w = 28, h = 24
        func fill(_ px: Int, _ py: Int, _ pw: Int, _ ph: Int, _ colour: Color) {
            g.fill(Path(CGRect(x: (x + CGFloat(px)) * u, y: (y + CGFloat(py)) * u, width: CGFloat(pw) * u, height: CGFloat(ph) * u)),
                   with: .color(colour))
        }
        let fringe = Color(red: 0.91, green: 0.86, blue: 0.75)
        for py in stride(from: 2, to: h - 2, by: 2) { fill(0, py, 2, 1, fringe); fill(w - 2, py, 2, 1, fringe) }
        fill(2, 0, w - 4, h, Color(red: 0.24, green: 0.16, blue: 0.23))
        fill(3, 1, w - 6, h - 2, Color(red: 0.85, green: 0.76, blue: 0.6))
        let field = Color(red: 0.56, green: 0.18, blue: 0.18)
        fill(5, 3, w - 10, h - 6, field)
        let dot = Color(red: 0.42, green: 0.13, blue: 0.15)
        for py in stride(from: 4, to: h - 4, by: 2) {
            for px in stride(from: 6 + (py % 4 != 0 ? 1 : 0), to: w - 6, by: 4) { fill(px, py, 1, 1, dot) }
        }
        let cx = w / 2, cy = h / 2, r = h / 4
        for (radius, colour) in [(r, Color(red: 0.85, green: 0.7, blue: 0.35)), (r - 2, field)] {
            for dy in -radius...radius {
                let half = radius - abs(dy)
                fill(cx - half, cy + dy, 2 * half + 1, 1, colour)
            }
        }
    }

    private struct LabelSpot {
        let text: GraphicsContext.ResolvedText
        let x: CGFloat, y: CGFloat, w: CGFloat
    }

    /// Where each room's name goes: on its north wall over cells with no
    /// furniture (or the back wall away from windows), else on the first
    /// empty stretch of floor wide enough, else the widest stretch found.
    private func labelSpots(u: CGFloat, in g: GraphicsContext) -> [LabelSpot] {
        let n = floor.size
        let cell = Self.cell
        func X(_ c: Int) -> CGFloat { Self.side + CGFloat(c % n) * cell }
        func Y(_ c: Int) -> CGFloat { Self.back + CGFloat(c / n) * cell }
        let rooms = Array(Set(floor.rooms)).sorted()
        return rooms.compactMap { room in
            let text = g.resolve(
                Text(floor.roomNames[room].uppercased())
                    .font(.system(size: 6 * u, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(red: 0.95, green: 0.92, blue: 0.85))
            )
            let w = ceil(text.measure(in: CGSize(width: 1000, height: 1000)).width / u) + 6
            let cells = (0..<(n * n)).filter { floor.rooms[$0] == room }
            guard let top = cells.map({ $0 / n }).min() else { return nil }

            func stretches(_ row: Int, _ ok: (Int) -> Bool) -> [(Int, Int)] {
                var found: [(Int, Int)] = []
                var col = 0
                while col < n {
                    let c = row * n + col
                    guard floor.rooms[c] == room, ok(c) else { col += 1; continue }
                    let start = col
                    while col < n, floor.rooms[row * n + col] == room, ok(row * n + col) { col += 1 }
                    found.append((row * n + start, col - start))
                }
                return found
            }
            var candidates: [(len: Int, x: CGFloat, y: CGFloat)] = []
            let ok: (Int) -> Bool = top == 0
                ? { !floor.windows.contains(cell: $0) }
                : { floor.furniture[$0] == nil }
            for (c, len) in stretches(top, ok) {
                candidates.append((len, X(c) + 2, top == 0 ? 10 : Y(c) + 3))
            }
            for row in top..<n {
                for (c, len) in stretches(row, { floor.furniture[$0] == nil }) {
                    candidates.append((len, X(c) + 2, Y(c) + (row == top && row > 0 ? Self.inner + 2 : 3)))
                }
            }
            let fit = candidates.first { CGFloat($0.len) * cell - 4 >= w } ?? candidates.max { $0.len < $1.len }
            guard let fit else { return nil }
            return LabelSpot(text: text, x: fit.x, y: fit.y, w: w)
        }
    }
}

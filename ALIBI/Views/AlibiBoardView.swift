import GameShell
import GridKit
import SwiftUI

/// Colours for the people. One hue per person, spread around the wheel;
/// every token also shows its initial, so colour is never the only cue.
enum AlibiPalette {
    static func person(_ index: Int, of count: Int) -> Color {
        Color(hue: Double(index) / Double(max(count, 1)), saturation: 0.55, brightness: 0.82)
    }

    /// A soft wash per room, so rooms read apart before the walls do.
    static func room(_ index: Int) -> Color {
        let hues = [0.08, 0.55, 0.3, 0.75, 0.15, 0.45, 0.9, 0.62, 0.22]
        return Color(hue: hues[index % hues.count], saturation: 0.18, brightness: 0.95)
    }

    static let wall = Color.primary.opacity(0.85)
    static let window = Color(hue: 0.55, saturation: 0.6, brightness: 0.9)
}

/// A person's round token: colour and initial.
struct PersonToken: View {
    let name: String
    let color: Color
    var size: CGFloat = 36
    var isSelected = false
    var isConflict = false
    var isHinted = false

    var body: some View {
        Text(String(name.prefix(1)))
            .font(.system(size: size * 0.5, weight: .heavy, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color, in: Circle())
            .overlay {
                Circle().strokeBorder(isConflict ? GameAccent.danger.color : .white.opacity(0.9), lineWidth: isConflict ? 3 : 1.5)
            }
            .overlay {
                if isSelected || isHinted {
                    Circle()
                        .strokeBorder(isHinted ? GameAccent.third.color : Color.primary, lineWidth: 2.5)
                        .padding(-5)
                }
            }
            .accessibilityLabel(name)
    }
}

/// The floor plan: room washes, walls, windows, furniture, crosses and
/// people. Taps and long presses come back as cell indices.
struct AlibiBoardView: View {
    let game: AlibiGame

    private var floor: Floor { game.alibi.floor }

    var body: some View {
        GridBoardView(
            columns: floor.size,
            rows: floor.size,
            gap: 0,
            onTap: { game.tap($0.row * floor.size + $0.column) },
            onLongPress: { game.clear($0.row * floor.size + $0.column) }
        ) { (position: GridBoardView<AlibiCellView>.Position, side: CGFloat) -> AlibiCellView in
            AlibiCellView(game: game, index: position.row * floor.size + position.column, side: side)
        }
        .overlay { roomLabels }
        .aspectRatio(1, contentMode: .fit)
    }

    /// Room names, drawn above the cells so a name can run across the
    /// cells of its room. The layout is the same `GridLayout` the board uses.
    private var roomLabels: some View {
        GeometryReader { proxy in
            let layout = GridLayout.fitting(columns: floor.size, rows: floor.size, gap: 0, in: proxy.size)
            let origin = layout.origin(centeredIn: proxy.size)
            ForEach(floor.labelAnchors(), id: \.room) { anchor in
                let frame = layout.frame(row: floor.row(anchor.cell), column: floor.column(anchor.cell), origin: origin)
                Text(floor.roomNames[anchor.room].uppercased())
                    .font(.system(size: max(7, layout.side * 0.17), weight: .heavy, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(Color.black.opacity(0.7))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, 3)
                    .background(AlibiPalette.room(anchor.room).opacity(0.85), in: Capsule())
                    .frame(width: frame.width * CGFloat(anchor.width) - layout.side * 0.12, alignment: .leading)
                    .offset(x: frame.minX + layout.side * 0.08, y: frame.minY + layout.side * 0.07)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// One cell of the plan.
struct AlibiCellView: View {
    let game: AlibiGame
    let index: Int
    let side: CGFloat

    private var floor: Floor { game.alibi.floor }

    var body: some View {
        let room = floor.rooms[index]
        let hintCell = game.hint?.showsCell == true ? game.hint?.cell : nil
        ZStack {
            AlibiPalette.room(room)
            if game.unavailableCells.contains(cell: index) {
                Color.black.opacity(0.22)
            }
            if let kind = floor.furniture[index] {
                Image(systemName: kind.symbol)
                    .font(.system(size: side * 0.38, weight: .semibold))
                    .offset(y: side * 0.08)
                    .foregroundStyle(Color.black.opacity(kind.blocks ? 0.62 : 0.3))
                    .accessibilityLabel(kind.rawValue)
            }
            if game.crosses.contains(cell: index) {
                Image(systemName: "xmark")
                    .font(.system(size: side * 0.5, weight: .bold))
                    .foregroundStyle(Color.black.opacity(0.45))
            }
            if let person = game.occupant(of: index) {
                PersonToken(
                    name: game.alibi.names[person],
                    color: AlibiPalette.person(person, of: game.alibi.people),
                    size: side * 0.72,
                    isSelected: game.selected == person,
                    isConflict: game.conflictPeople.contains(person)
                )
            }
            if hintCell == index {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(GameAccent.third.color, lineWidth: 3)
                    .padding(3)
            }
            walls
        }
        .frame(width: side, height: side)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(game.accessibilityLabel(cell: index))
        .accessibilityHint(game.accessibilityHintText)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { game.tap(index) }
        .accessibilityAction(named: "Clear") { game.clear(index) }
    }

    /// Each cell draws half of every wall it shares and all of an outer
    /// wall, so walls meet without gaps. A window is a light stripe on an
    /// outer wall.
    private var walls: some View {
        let size = floor.size
        let r = floor.row(index), c = floor.column(index)
        let room = floor.rooms[index]
        let thick = max(2, side * 0.06)
        let hasWindow = floor.windows.contains(cell: index)

        struct Edge {
            let from: CGPoint
            let to: CGPoint
            let outer: Bool
            let wall: Bool
        }
        let edges = [
            Edge(from: .zero, to: CGPoint(x: side, y: 0), outer: r == 0, wall: r == 0 || floor.rooms[index - size] != room),
            Edge(from: CGPoint(x: 0, y: side), to: CGPoint(x: side, y: side), outer: r == size - 1, wall: r == size - 1 || floor.rooms[index + size] != room),
            Edge(from: .zero, to: CGPoint(x: 0, y: side), outer: c == 0, wall: c == 0 || floor.rooms[index - 1] != room),
            Edge(from: CGPoint(x: side, y: 0), to: CGPoint(x: side, y: side), outer: c == size - 1, wall: c == size - 1 || floor.rooms[index + 1] != room),
        ]

        return Canvas { context, _ in
            for edge in edges {
                var path = Path()
                path.move(to: edge.from)
                path.addLine(to: edge.to)
                if edge.wall {
                    context.stroke(path, with: .color(AlibiPalette.wall), lineWidth: edge.outer ? thick * 2 : thick)
                    if edge.outer && hasWindow {
                        var pane = Path()
                        let inset = side * 0.22
                        let dx = edge.to.x - edge.from.x, dy = edge.to.y - edge.from.y
                        pane.move(to: CGPoint(x: edge.from.x + dx * inset / side, y: edge.from.y + dy * inset / side))
                        pane.addLine(to: CGPoint(x: edge.to.x - dx * inset / side, y: edge.to.y - dy * inset / side))
                        context.stroke(pane, with: .color(AlibiPalette.window), lineWidth: thick * 1.2)
                    }
                } else {
                    context.stroke(path, with: .color(Color.black.opacity(0.12)), lineWidth: 0.5)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

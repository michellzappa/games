import GameShell
import GridKit
import SwiftUI

/// One stone slab: half a creature on each edge, cut by the tile's
/// outline, so two tiles side by side show the whole creature.
struct TideTileView: View {
    let tile: TideTile
    let side: CGFloat
    var lifted = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: side * 0.14, style: .continuous)
        ZStack {
            shape.fill(TidePalette.stone)
            ZStack {
                ForEach(Side.allCases, id: \.self) { edge in
                    let creature = tile.edge(edge)
                    Circle()
                        .fill(creature.color)
                        .overlay(Circle().strokeBorder(TideInk.color.opacity(0.55), lineWidth: max(1, side * 0.02)))
                        .frame(width: side * 0.56, height: side * 0.56)
                        .position(midpoint(edge))
                    Image(systemName: creature.symbol)
                        .font(.system(size: side * 0.15, weight: .bold))
                        .foregroundStyle(TideInk.color.opacity(0.75))
                        .position(inset(edge))
                }
            }
            .frame(width: side, height: side)
            .clipShape(shape)
            shape.strokeBorder(TideInk.color, lineWidth: max(1.5, side * 0.035))
        }
        .frame(width: side, height: side)
        .shadow(color: .black.opacity(lifted ? 0.35 : 0.18), radius: lifted ? side * 0.08 : side * 0.03, y: lifted ? side * 0.06 : side * 0.02)
        .accessibilityElement()
        .accessibilityLabel(label)
    }

    private var label: String {
        "Tile: \(tile.edge(.north).name) top, \(tile.edge(.east).name) right, \(tile.edge(.south).name) bottom, \(tile.edge(.west).name) left"
    }

    private func midpoint(_ edge: Side) -> CGPoint {
        CGPoint(x: side / 2 + CGFloat(edge.dx) * side / 2, y: side / 2 + CGFloat(edge.dy) * side / 2)
    }

    private func inset(_ edge: Side) -> CGPoint {
        CGPoint(x: side / 2 + CGFloat(edge.dx) * side * 0.36, y: side / 2 + CGFloat(edge.dy) * side * 0.36)
    }
}

/// The pool on the shore. It fits the pool's bounding box plus one ring
/// of spots (never smaller than 5 by 6) with `GridLayout`; legal spots for
/// the selected tile glow, and anemones sit where four tiles meet.
struct TidePoolView: View {
    let pool: TidePool
    var legal: [Spot] = []
    /// Legal spots that would close a square: they show a bud.
    var closing: Set<Spot> = []
    /// The coach's spot, ringed.
    var suggested: Spot?
    /// Cells to point at in a lesson.
    var marked: Set<Spot> = []
    var choosing: Spot?
    var bloom: TidePool.Gap?
    var bloomToken = 0
    var onPlace: ((Spot) -> Void)?

    @Environment(\.estReduceMotion) private var reduceMotion

    private static let gap: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            let frame = viewport
            let layout = GridKit.GridLayout.fitting(columns: frame.columns, rows: frame.rows, gap: Self.gap, in: geo.size, maximumSide: 96)
            let origin = layout.origin(centeredIn: geo.size)
            ZStack(alignment: .topLeading) {
                ForEach(legal, id: \.self) { spot in
                    let rect = rect(spot, frame, layout, origin)
                    Button { onPlace?(spot) } label: {
                        RoundedRectangle(cornerRadius: rect.width * 0.14, style: .continuous)
                            .fill(TidePalette.water.opacity(0.18))
                            .overlay(
                                RoundedRectangle(cornerRadius: rect.width * 0.14, style: .continuous)
                                    .strokeBorder(TidePalette.water, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                            )
                    }
                    .buttonStyle(.plain)
                    .overlay {
                        if closing.contains(spot) {
                            Image(systemName: "camera.macro")
                                .font(.system(size: rect.width * 0.3, weight: .bold))
                                .foregroundStyle(TidePalette.water)
                                .allowsHitTesting(false)
                        }
                    }
                    .overlay {
                        if suggested == spot {
                            RoundedRectangle(cornerRadius: rect.width * 0.14, style: .continuous)
                                .strokeBorder(GameAccent.third.color, lineWidth: 4)
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                    .accessibilityLabel(closing.contains(spot) ? "Place here, closes a square" : "Place here")
                }
                ForEach(pool.cells.keys.sorted(), id: \.self) { spot in
                    let rect = rect(spot, frame, layout, origin)
                    TideTileView(tile: pool.cells[spot]!, side: rect.width)
                        .overlay {
                            if marked.contains(spot) {
                                RoundedRectangle(cornerRadius: rect.width * 0.14, style: .continuous)
                                    .strokeBorder(GameAccent.third.color, lineWidth: 4)
                            }
                        }
                        .position(x: rect.midX, y: rect.midY)
                }
                ForEach(pool.gaps, id: \.self) { gap in
                    let corner = rect(gap.square, frame, layout, origin)
                    AnemoneView(creature: gap.creature, side: layout.side, blooming: gap == bloom && !reduceMotion, token: bloomToken)
                        .position(x: corner.maxX + Self.gap / 2, y: corner.maxY + Self.gap / 2)
                }
                if let choosing {
                    let corner = rect(choosing, frame, layout, origin)
                    Circle()
                        .strokeBorder(GameAccent.third.color, lineWidth: 3)
                        .frame(width: layout.side * 0.6, height: layout.side * 0.6)
                        .position(x: corner.maxX + Self.gap / 2, y: corner.maxY + Self.gap / 2)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: frame)
        }
    }

    private struct Viewport: Equatable {
        let minX: Int
        let minY: Int
        let columns: Int
        let rows: Int
    }

    private var viewport: Viewport {
        let b = pool.bounds
        var minX = b.min.x - 1, maxX = b.max.x + 1
        var minY = b.min.y - 1, maxY = b.max.y + 1
        while maxX - minX + 1 < 5 { minX -= 1; if maxX - minX + 1 < 5 { maxX += 1 } }
        while maxY - minY + 1 < 6 { minY -= 1; if maxY - minY + 1 < 6 { maxY += 1 } }
        return Viewport(minX: minX, minY: minY, columns: maxX - minX + 1, rows: maxY - minY + 1)
    }

    private func rect(_ spot: Spot, _ frame: Viewport, _ layout: GridKit.GridLayout, _ origin: CGPoint) -> CGRect {
        layout.frame(row: spot.y - frame.minY, column: spot.x - frame.minX, origin: origin)
    }
}

/// The hero moment: an anemone opening in the gap between four tiles. A
/// shut bud (every seam colour already open) is a small grey stone.
struct AnemoneView: View {
    let creature: Creature?
    let side: CGFloat
    var blooming = false
    var token = 0

    @State private var scale: CGFloat = 1
    @State private var ring: CGFloat = 0

    var body: some View {
        ZStack {
            if let creature {
                Circle()
                    .stroke(creature.color.opacity(1 - ring), lineWidth: 3)
                    .frame(width: side * (0.5 + ring * 1.4), height: side * (0.5 + ring * 1.4))
                Circle()
                    .fill(creature.color)
                    .overlay(Circle().strokeBorder(TideInk.color, lineWidth: max(1.5, side * 0.03)))
                    .frame(width: side * 0.44, height: side * 0.44)
                    .scaleEffect(scale)
                Image(systemName: "camera.macro")
                    .font(.system(size: side * 0.2, weight: .bold))
                    .foregroundStyle(TideInk.color)
                    .scaleEffect(scale)
            } else {
                Circle()
                    .fill(Color.gray.opacity(0.6))
                    .overlay(Circle().strokeBorder(TideInk.color.opacity(0.6), lineWidth: 1))
                    .frame(width: side * 0.18, height: side * 0.18)
            }
        }
        .allowsHitTesting(false)
        .accessibilityLabel(creature.map { "\($0.name) anemone" } ?? "Shut bud")
        .onAppear { if blooming { play() } }
        .onChange(of: token) { _, _ in if blooming { play() } }
    }

    private func play() {
        scale = 0.1
        ring = 0
        withAnimation(.spring(response: 0.9, dampingFraction: 0.55)) { scale = 1 }
        withAnimation(.easeOut(duration: 1.4)) { ring = 1 }
    }
}

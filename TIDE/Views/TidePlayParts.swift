import GameShell
import SwiftUI

/// The parts of a turn that the game screen and the tutorial's practice
/// pool share: the buds, the board, and the hand or colour chooser with
/// its one status line.
extension TideGame {
    /// The coach's spot for the selected tile, after a hint.
    var suggestedSpot: Spot? {
        if case .place(let tile, let spot) = advice?.move, tile == selected { return spot }
        return nil
    }

    /// One line that says what this turn offers, or the coach's reason
    /// after a hint.
    var statusLine: String {
        if let advice { return advice.reason }
        if mustWash { return "Nothing fits. Tap a tile to wash it away." }
        if !closingSpots.isEmpty { return "A spot with a bud closes a square and opens an anemone." }
        if otherTileCloses { return "The other tile can close a square. Tap it to see where." }
        return "Nothing closes a square this turn. Build a corner: three tiles around an empty cell."
    }
}

/// One bud per anemone the pool needs; it fills when that colour opens.
struct TideBuds: View {
    let game: TideGame

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Creature.allCases.prefix(game.goal)) { creature in
                TideBud(creature: creature, open: game.pool.opened.contains(creature))
            }
        }
    }
}

struct TideBud: View {
    let creature: Creature
    let open: Bool
    var size: CGFloat = 26

    var body: some View {
        Circle()
            .fill(open ? creature.color : Color.clear)
            .overlay(Circle().strokeBorder(open ? TideInk.color : creature.color.opacity(0.7), lineWidth: 2))
            .overlay {
                Image(systemName: creature.symbol)
                    .font(.system(size: size * 0.4, weight: .bold))
                    .foregroundStyle(open ? TideInk.color : creature.color.opacity(0.7))
            }
            .frame(width: size, height: size)
            .accessibilityLabel("\(creature.name) anemone, \(open ? "open" : "closed")")
    }
}

struct TideBoard: View {
    let game: TideGame

    var body: some View {
        TidePoolView(
            pool: game.pool,
            legal: game.legalSpots,
            closing: game.closingSpots,
            suggested: game.suggestedSpot,
            choosing: game.choice?.square,
            bloom: game.lastBloom,
            bloomToken: game.bloomToken,
            onPlace: { game.place(at: $0) }
        )
    }
}

/// The hand of two (or the colour chooser) and the status line under it.
struct TideTurnPanel: View {
    let game: TideGame
    var tileSide: CGFloat = 78

    var body: some View {
        Group {
            if game.status == .choosing, let choice = game.choice {
                chooser(choice.colours)
            } else {
                hand
            }
        }
        .frame(height: tileSide + 72)
    }

    private var hand: some View {
        VStack(spacing: 6) {
            HStack(spacing: 24) {
                ForEach(Array(game.hand.enumerated()), id: \.element.id) { index, tile in
                    let chosen = index == game.selected && !game.mustWash
                    let washTip = game.advice?.move == .wash(tile: index)
                    Button {
                        if game.mustWash { game.wash(index) } else { game.select(index) }
                    } label: {
                        TideTileView(tile: tile, side: tileSide, lifted: chosen)
                            .overlay(
                                RoundedRectangle(cornerRadius: tileSide * 0.14, style: .continuous)
                                    .strokeBorder(GameAccent.third.color, lineWidth: chosen || washTip ? 4 : 0)
                            )
                            .opacity(game.pool.spots(for: tile).isEmpty ? 0.5 : 1)
                            .scaleEffect(chosen ? 1.06 : 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(game.mustWash ? "Washes this tile away" : "Selects this tile")
                }
            }
            .animation(.easeOut(duration: 0.15), value: game.selected)
            status(game.statusLine, strong: game.advice != nil)
        }
    }

    private func chooser(_ colours: [Creature]) -> some View {
        VStack(spacing: 6) {
            Text("Which anemone opens?")
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 10) {
                ForEach(colours) { creature in
                    Button { game.choose(creature) } label: {
                        VStack(spacing: 4) {
                            Circle()
                                .fill(creature.color)
                                .overlay(Circle().strokeBorder(TideInk.color, lineWidth: 2))
                                .overlay(Image(systemName: creature.symbol).font(.system(size: 16, weight: .bold)).foregroundStyle(TideInk.color))
                                .frame(width: 46, height: 46)
                                .overlay {
                                    if game.advice?.move == .choose(creature) {
                                        Circle().strokeBorder(GameAccent.third.color, lineWidth: 4).frame(width: 56, height: 56)
                                    }
                                }
                            Text(creature.name).font(.caption2)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            status(game.advice?.reason ?? "Each colour opens once. Take the one that will be hardest to get later.", strong: game.advice != nil)
        }
    }

    private func status(_ text: String, strong: Bool) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(strong ? .primary : .secondary)
            .multilineTextAlignment(.center)
            .lineLimit(3)
            .minimumScaleFactor(0.85)
            .padding(.horizontal, 20)
    }
}

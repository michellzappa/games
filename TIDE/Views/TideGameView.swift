import GameShell
import SwiftUI

/// One pool: chrome row, the buds, the pool, the hand of two, the tide
/// line, and the end card. No score and no timer during play.
struct TideGameView: View {
    let level: TideLevel
    let onExit: () -> Void
    let onAgain: () -> Void

    @State private var game: TideGame
    @State private var showExitConfirm = false
    @State private var recorded = false
    @State private var newBest = false
    @State private var showEnd = false

    init(level: TideLevel, onExit: @escaping () -> Void, onAgain: @escaping () -> Void) {
        self.level = level
        self.onExit = onExit
        self.onAgain = onAgain
        _game = State(initialValue: TideGame(level: level))
    }

    var body: some View {
        VStack(spacing: 12) {
            chrome
            buds
            TidePoolView(
                pool: game.pool,
                legal: game.legalSpots,
                choosing: game.choice?.square,
                bloom: game.lastBloom,
                bloomToken: game.bloomToken,
                onPlace: { game.place(at: $0) }
            )
            .padding(.horizontal, 8)
            .frame(maxHeight: .infinity)
            if game.status == .choosing, let choice = game.choice {
                chooser(choice.colours)
            } else {
                handRow
            }
            tideLine
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Appearance.shared.gameBackground)
        .overlay {
            if showEnd { endCard }
        }
        .haptic(game.pulse)
        .onChange(of: game.placeToken) { _, _ in GameAudio.shared.play(.deal) }
        .onChange(of: game.bloomToken) { _, _ in
            GameAudio.shared.play(.chime(step: game.anemones))
            TIDEEvent.anemoneOpened.record()
        }
        .onChange(of: game.isOver) { _, over in
            guard over, !recorded else { return }
            recorded = true
            finish()
        }
        .onAppear {
            TIDEEvent.gameStarted.record()
            if case .daily = level.kind { TIDEEvent.dailyStarted.record() }
        }
        .confirmationDialog("Leave this pool?", isPresented: $showExitConfirm, titleVisibility: .visible) {
            Button("Leave", role: .destructive, action: onExit)
            Button("Keep playing", role: .cancel) {}
        }
    }

    private func finish() {
        TIDEEvent.gameCompleted.record()
        if case .daily = level.kind { TIDEEvent.dailyCompleted.record() }
        let won = game.status == .won
        won ? TIDEEvent.poolWon.record() : TIDEEvent.poolEbbed.record()
        if case .random = level.kind { TIDEEvent.shore(level.shore, won: won) }
        for _ in 0..<game.turn.washed { TIDEEvent.tileWashed.record() }
        if game.undoUsed { TIDEEvent.undoUsed.record() }
        newBest = TIDEStats.shared.record(game)
        if let score = TIDELeaderboard.score(for: game) {
            _ = GameCenterManager.shared.submit(score)
        }
        // Let the last bloom land before the card covers the pool.
        DispatchQueue.main.asyncAfter(deadline: .now() + (won ? 1.6 : 0.6)) {
            withAnimation { showEnd = true }
            if won { GameAudio.shared.play(.completion) }
        }
    }

    private var chrome: some View {
        HStack {
            GameExitButton(accessibilityLabel: "Leave pool") {
                if game.isOver { onExit() } else { showExitConfirm = true }
            }
            Spacer()
            Text(level.title).font(.headline)
            Spacer()
            Button { game.undo() } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(.game(.quiet, tint: .second, size: .icon))
            .disabled(!game.canUndo)
            .accessibilityLabel("Undo")
        }
        .padding(.horizontal, 20)
    }

    /// One bud per anemone the shore needs; it fills when that colour opens.
    private var buds: some View {
        HStack(spacing: 8) {
            ForEach(Creature.allCases.prefix(level.shore.colours)) { creature in
                let open = game.pool.opened.contains(creature)
                Circle()
                    .fill(open ? creature.color : Color.clear)
                    .overlay(Circle().strokeBorder(open ? TideInk.color : creature.color.opacity(0.7), lineWidth: 2))
                    .overlay {
                        Image(systemName: creature.symbol)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(open ? TideInk.color : creature.color.opacity(0.7))
                    }
                    .frame(width: 26, height: 26)
                    .accessibilityLabel("\(creature.name) anemone, \(open ? "open" : "closed")")
            }
        }
    }

    private var handRow: some View {
        VStack(spacing: 6) {
            HStack(spacing: 24) {
                ForEach(Array(game.hand.enumerated()), id: \.element.id) { index, tile in
                    let chosen = index == game.selected
                    Button {
                        if game.mustWash { game.wash(index) } else { game.select(index) }
                    } label: {
                        TideTileView(tile: tile, side: 78, lifted: chosen && !game.mustWash)
                            .overlay(
                                RoundedRectangle(cornerRadius: 78 * 0.14, style: .continuous)
                                    .strokeBorder(GameAccent.third.color, lineWidth: chosen && !game.mustWash ? 4 : 0)
                            )
                            .opacity(game.pool.spots(for: tile).isEmpty ? 0.5 : 1)
                            .scaleEffect(chosen && !game.mustWash ? 1.06 : 1)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(game.mustWash ? "Washes this tile away" : "Selects this tile")
                }
            }
            .animation(.easeOut(duration: 0.15), value: game.selected)
            Text(game.mustWash ? "Nothing fits. Tap a tile to wash it away." : "Pick a tile, then a glowing spot.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(height: 112)
    }

    private func chooser(_ colours: [Creature]) -> some View {
        VStack(spacing: 8) {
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
                                .frame(width: 48, height: 48)
                            Text(creature.name).font(.caption2)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 112)
    }

    /// Tiles left, as water that ebbs.
    private var tideLine: some View {
        GeometryReader { geo in
            let share = CGFloat(game.tilesLeft) / CGFloat(max(1, level.shore.tiles))
            ZStack(alignment: .leading) {
                Capsule().fill(TidePalette.water.opacity(0.15))
                Capsule().fill(TidePalette.water.opacity(0.75))
                    .frame(width: max(8, geo.size.width * share))
            }
        }
        .frame(height: 8)
        .padding(.horizontal, 32)
        .animation(.easeInOut(duration: 0.4), value: game.tilesLeft)
        .accessibilityElement()
        .accessibilityLabel("\(game.tilesLeft) tiles left")
    }

    private var endCard: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            if game.status == .won {
                ConfettiView(colors: Creature.allCases.prefix(level.shore.colours).map(\.color)).ignoresSafeArea()
            }
            VStack(spacing: 16) {
                if game.status == .won {
                    Text(newBest ? "New best" : "Pool complete")
                        .font(.system(size: 32, weight: .black, design: .rounded))
                    Text("\(game.score)")
                        .font(.system(size: 48, weight: .black, design: .rounded))
                        .monospacedDigit()
                    Text("\(game.anemones) anemones, \(game.score - game.anemones) tiles left.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("The tide went out")
                        .font(.system(size: 28, weight: .black, design: .rounded))
                    Text("\(game.anemones) of \(level.shore.colours) anemones open.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                VStack(spacing: 10) {
                    Button(level.kind == .random ? "New pool" : "Play again", action: onAgain)
                        .buttonStyle(.game(.primary, tint: .second, size: .large))
                    Button("Back", action: onExit)
                        .buttonStyle(.game(.quiet, size: .large))
                    MoreGamesButton()
                }
            }
            .padding(24)
            .frame(maxWidth: 360)
            .glassPanel(cornerRadius: 24)
            .padding(24)
        }
        .transition(.opacity)
    }
}

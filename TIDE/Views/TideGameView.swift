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
            TideBuds(game: game)
            TideBoard(game: game)
                .padding(.horizontal, 8)
                .frame(maxHeight: .infinity)
            TideTurnPanel(game: game)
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
            Button { game.hint() } label: {
                Image(systemName: "lightbulb")
            }
            .buttonStyle(.game(.quiet, tint: .third, size: .icon))
            .disabled(game.isOver)
            .accessibilityLabel("Show a good move")
            Button { game.undo() } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .buttonStyle(.game(.quiet, tint: .second, size: .icon))
            .disabled(!game.canUndo)
            .accessibilityLabel("Undo")
        }
        .padding(.horizontal, 20)
    }

    /// Tiles left, as water that ebbs.
    private var tideLine: some View {
        GeometryReader { geo in
            let share = CGFloat(game.tilesLeft) / CGFloat(max(1, level.tiles))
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
                ConfettiView(colors: Creature.allCases.prefix(level.colours).map(\.color)).ignoresSafeArea()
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
                    Text("\(game.anemones) of \(level.colours) anemones open.")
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

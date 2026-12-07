import GameShell
import SwiftUI

/// Loads a case off the main actor, then plays it.
struct AlibiGameView: View {
    let level: AlibiLevel
    let onExit: () -> Void
    let onNext: (AlibiLevel) -> Void

    @State private var game: AlibiGame?

    var body: some View {
        Group {
            if let game {
                AlibiPlayView(game: game, onExit: onExit, onNext: onNext)
            } else {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Setting the scene")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Appearance.shared.gameBackground)
        .task {
            let level = level
            let alibi = await Task.detached(priority: .userInitiated) { level.makeCase() }.value
            game = AlibiGame(level: level, alibi: alibi)
        }
    }
}

/// One case: chrome row, the board, the people and their clues, the
/// accusation and the end card.
private struct AlibiPlayView: View {
    @Bindable var game: AlibiGame
    let onExit: () -> Void
    let onNext: (AlibiLevel) -> Void

    @State private var showExitConfirm = false
    @State private var recorded = false
    /// The end card waits a beat after the solve, so the stamp lands first.
    @State private var showEndCard = false
    @State private var newBest = false
    @State private var noHint = false
    @State private var showRules = false
    @State private var countedHint = false
    @AppStorage("hapticsEnabled") private var hapticsEnabled = true
    @AppStorage("alibiPixelBoard") private var pixelBoard = true

    private var alibi: AlibiCase { game.alibi }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width > proxy.size.height * 1.1
            VStack(spacing: 10) {
                chrome
                if wide {
                    HStack(alignment: .top, spacing: 20) {
                        board
                            .frame(maxWidth: proxy.size.height * 0.85)
                        sidePanel(width: proxy.size.width * 0.4)
                    }
                    .padding(.horizontal, 20)
                } else {
                    // The map takes the full width at its own height, so a
                    // crowded case file below can never shrink it; the
                    // roster and the clues share what is left.
                    board
                        .frame(width: proxy.size.width, height: AlibiMap.height(width: proxy.size.width, size: alibi.floor.size, pixel: showsPixel))
                    sidePanel(width: proxy.size.width - 24)
                        .padding(.horizontal, 12)
                }
            }
            .padding(.vertical, 10)
        }
        .overlay {
            if game.phase == .accusing { accuseCard }
            if game.phase == .solved && showEndCard { endCard }
        }
        .sensoryFeedback(.selection, trigger: FeedbackTrigger(value: game.moveToken, enabled: hapticsEnabled))
        .onChange(of: game.phase) { _, phase in
            guard phase == .solved, !recorded else { return }
            recorded = true
            Task {
                try? await Task.sleep(for: .seconds(1.3))
                withAnimation(.easeOut(duration: 0.25)) { showEndCard = true }
            }
            newBest = AlibiProgress.shared.record(
                level: game.level, centiseconds: game.centiseconds, stars: game.stars,
                hintUsed: game.hintUsed, wrongAccusations: game.wrongAccusations
            )
            AlibiEvent.gameCompleted.record()
            AlibiEvent.caseSolved.record()
            if case .pack(let pack, _) = game.level.kind, let score = AlibiLeaderboard.score(for: pack) {
                _ = GameCenterManager.shared.submit(score)
            }
        }
        .onChange(of: game.hintUsed) { _, used in
            guard used, !countedHint else { return }
            countedHint = true
            AlibiEvent.hintUsed.record()
        }
        .sheet(isPresented: $showRules) {
            AlibiRulesView(alibi: alibi) { showRules = false }
        }
        .onAppear { AlibiEvent.gameStarted.record() }
        .confirmationDialog("Leave this case?", isPresented: $showExitConfirm, titleVisibility: .visible) {
            Button("Leave", role: .destructive, action: onExit)
            Button("Keep playing", role: .cancel) {}
        }
    }

    private var board: some View { AlibiMap(game: game, pixel: showsPixel) }

    // MARK: Chrome

    private var chrome: some View {
        HStack(spacing: 10) {
            GameExitButton(accessibilityLabel: "Leave case") {
                if game.phase == .solved || game.placement.allSatisfy({ $0 == nil }) {
                    onExit()
                } else {
                    showExitConfirm = true
                }
            }
            Spacer()
            TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                Text(TimeFormat.clock(game.elapsed()))
                    .font(.system(.title3, design: .monospaced).weight(.bold))
                    .monospacedDigit()
            }
            .accessibilityLabel("\(game.level.title), time")
            Spacer()
            Button { showRules = true } label: { Image(systemName: "questionmark") }
                .buttonStyle(.game(.quiet, tint: .second, size: .icon))
                .accessibilityLabel("How to play")
            Button { pixelBoard.toggle() } label: { Image(systemName: pixelBoard ? "square.grid.2x2" : "photo") }
                .buttonStyle(.game(.quiet, tint: .second, size: .icon))
                .accessibilityLabel(pixelBoard ? "Show plain plan" : "Show pixel board")
            Button { game.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                .buttonStyle(.game(.quiet, tint: .second, size: .icon))
                .disabled(!game.canUndo)
                .accessibilityLabel("Undo")
            Button {
                noHint = !game.requestHint()
                if !noHint { GameAudio.shared.play(.hint) }
            } label: { Image(systemName: "lightbulb") }
                .buttonStyle(.game(.quiet, tint: .third, size: .icon))
                .disabled(game.phase != .placing)
                .accessibilityLabel("Hint")
        }
        .padding(.horizontal, 20)
    }

    // MARK: People and clues

    private var showsPixel: Bool { pixelBoard && AlibiPixelArt.shared.isAvailable }

    private func sidePanel(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            AlibiRoster(game: game, width: width, pixel: showsPixel)
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    AlibiCaseFile(game: game, pixel: showsPixel)
                    AlibiStatusLine(game: game, noHint: noHint)
                }
                .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Accusation and end

    private var accuseCard: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("Who did it?")
                    .font(.system(size: 30, weight: .black, design: .monospaced))
                AlibiAccusePanel(game: game, pixel: showsPixel) { AlibiEvent.wrongAccusation.record() }
            }
            .padding(24)
            .frame(maxWidth: 380)
            .alibiPanel()
            .padding(24)
        }
        .transition(.opacity)
    }

    private var nextLevel: AlibiLevel? {
        guard case .pack(let pack, let index) = game.level.kind, index + 1 < AlibiPack.levels else { return nil }
        return .pack(pack, index: index + 1)
    }

    private var endCard: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            ConfettiView().ignoresSafeArea()
            VStack(spacing: 16) {
                Text(newBest ? "New best" : "Case closed")
                    .font(.system(size: 32, weight: .black, design: .monospaced))
                Text("\(alibi.names[alibi.murderer]) did it.")
                    .font(.headline)
                Text(TimeFormat.clock(game.elapsed()))
                    .font(.system(size: 40, weight: .black, design: .monospaced))
                    .monospacedDigit()
                HStack(spacing: 6) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: index < game.stars ? "star.fill" : "star")
                            .foregroundStyle(GameAccent.third.color)
                    }
                }
                .font(.title2)
                .accessibilityLabel("\(game.stars) of 3 stars")
                VStack(spacing: 10) {
                    if let nextLevel {
                        Button("Next case") { onNext(nextLevel) }
                            .buttonStyle(.game(.primary, tint: .second, size: .large))
                    }
                    Button("Back", action: onExit)
                        .buttonStyle(.game(nextLevel == nil ? .primary : .quiet, tint: .second, size: .large))
                }
            }
            .padding(24)
            .frame(maxWidth: 360)
            .alibiPanel()
            .padding(24)
        }
        .transition(.opacity)
    }
}

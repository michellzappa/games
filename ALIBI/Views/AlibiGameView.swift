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
            AlibiSkin.current = level.skin
            let alibi = await Task.detached(priority: .userInitiated) { level.makeCase() }.value
            let started = AlibiGame(level: level, alibi: alibi, helpLevel: AlibiHelpLevel.current)
            AlibiGame.stageForScreenshot(started)
            game = started
        }
    }
}

/// One case: chrome row, the board, the people and their clues, the
/// end card.
private struct AlibiPlayView: View {
    @Bindable var game: AlibiGame
    let onExit: () -> Void
    let onNext: (AlibiLevel) -> Void

    @AppStorage(AlibiHelpLevel.storageKey) private var helpLevelRaw = AlibiHelpLevel.standard.rawValue
    @State private var showExitConfirm = false
    @State private var recorded = false
    /// The end card waits a beat after the solve, so the stamp lands first.
    @State private var showEndCard = false
    @State private var showConfetti = true
    @State private var newBest = false
    @State private var noHint = false
    @State private var showRules = false
    @State private var countedHint = false
    /// False once the case screen is gone, so a late end card cannot ask for a rating.
    @State private var onScreen = true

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
            // A short burst over the map as the stamp lands, then gone:
            // falling dots must never sit on the result or its buttons.
            if game.phase == .solved && showConfetti {
                ConfettiView().ignoresSafeArea().allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .haptic(game.haptic)
        .onChange(of: game.phase) { _, phase in
            guard phase == .solved, !recorded else { return }
            recorded = true
            GameAudio.shared.play(.completion)
            Task {
                try? await Task.sleep(for: .seconds(1.6))
                withAnimation(.spring(duration: 0.5)) { showEndCard = true }
                // The satisfaction moment: the end card of a solved case, after the stamp.
                if onScreen { RatingPrompt.shared.recordSatisfaction() }
                try? await Task.sleep(for: .seconds(1.4))
                withAnimation(.easeOut(duration: 0.8)) { showConfetti = false }
            }
            newBest = AlibiProgress.shared.record(
                level: game.level, centiseconds: game.centiseconds, stars: game.stars,
                hintUsed: game.hintUsed
            )
            AlibiEvent.solved(game.level)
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
        .onDisappear {
            onScreen = false
            RatingPrompt.shared.cancelPending()
        }
        .onAppear {
            game.helpLevel = AlibiHelpLevel(rawValue: helpLevelRaw) ?? .standard
            AlibiEvent.started(game.level)
        }
        .onChange(of: helpLevelRaw) { _, raw in
            game.helpLevel = AlibiHelpLevel(rawValue: raw) ?? .standard
        }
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

    /// The plain plan is only a fallback for missing art: the pixel house
    /// is the game, and VoiceOver reads it cell by cell.
    private var showsPixel: Bool { AlibiPixelArt.shared.isAvailable }

    /// The roster and the case file; once the case is closed, the result
    /// takes their place, so the solved map with its stamp, the lit room
    /// and the ringed killer stays in view as long as the player likes.
    private func sidePanel(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if game.phase == .solved && showEndCard {
                endCard
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                AlibiRoster(game: game, width: width, pixel: showsPixel)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        AlibiCaseFile(game: game, pixel: showsPixel)
                        AlibiStatusLine(game: game, noHint: noHint)
                    }
                    .padding(.bottom, 8)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: End

    private var nextLevel: AlibiLevel? {
        guard case .pack(let pack, let index) = game.level.kind, index + 1 < AlibiPack.levels else { return nil }
        return .pack(pack, index: index + 1)
    }

    /// The result, in the space the roster and the case file had. It must
    /// fit without scrolling on the smallest phone under an 8 by 8 map:
    /// the verdict, then time and stars on one line, then the two buttons
    /// side by side, both plainly buttons.
    private var endCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                PersonGlyph(alibi: alibi, person: alibi.murderer, size: 40, pixel: showsPixel)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(alibi.names[alibi.murderer]) did it.")
                        .font(.system(size: 22, weight: .black, design: .monospaced))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(AlibiRules.verdict(in: alibi))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }
            }
            HStack(spacing: 10) {
                Text(TimeFormat.clock(game.elapsed()))
                    .font(.system(size: 22, weight: .black, design: .monospaced))
                    .monospacedDigit()
                HStack(spacing: 4) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: index < game.stars ? "star.fill" : "star")
                            .foregroundStyle(GameAccent.third.color)
                    }
                }
                .font(.title3)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(game.stars) of 3 stars")
                Spacer(minLength: 0)
                if newBest {
                    Text("New best")
                        .font(.system(.footnote, design: .monospaced, weight: .black))
                        .foregroundStyle(GameAccent.third.color)
                }
            }
            HStack(spacing: 10) {
                Button("Back", action: onExit)
                    .buttonStyle(.game(nextLevel == nil ? .primary : .secondary, tint: .second, size: .large))
                if let nextLevel {
                    Button("Next case") {
                        RatingPrompt.shared.cancelPending()
                        onNext(nextLevel)
                    }
                    .buttonStyle(.game(.primary, tint: .second, size: .large))
                }
            }
        }
        .padding(14)
        .frame(maxWidth: 480, alignment: .leading)
        .alibiPanel()
        .frame(maxWidth: .infinity)
    }
}

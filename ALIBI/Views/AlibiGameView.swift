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
    @State private var newBest = false
    @State private var noHint = false
    @State private var showRules = false
    @AppStorage("alibiHasSeenRules") private var hasSeenRules = false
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
                        .frame(width: proxy.size.width, height: boardHeight(width: proxy.size.width))
                    sidePanel(width: proxy.size.width - 24)
                        .padding(.horizontal, 12)
                }
            }
            .padding(.vertical, 10)
        }
        .overlay {
            if game.phase == .accusing { accuseCard }
            if game.phase == .solved { endCard }
        }
        .sensoryFeedback(.selection, trigger: FeedbackTrigger(value: game.moveToken, enabled: hapticsEnabled))
        .onChange(of: game.phase) { _, phase in
            guard phase == .solved, !recorded else { return }
            recorded = true
            GameAudio.shared.play(.completion)
            newBest = AlibiProgress.shared.record(level: game.level, centiseconds: game.centiseconds, stars: game.stars)
        }
        .sheet(isPresented: $showRules) {
            AlibiRulesView(alibi: alibi) {
                hasSeenRules = true
                showRules = false
            }
        }
        .onAppear {
            if !hasSeenRules { showRules = true }
        }
        .confirmationDialog("Leave this case?", isPresented: $showExitConfirm, titleVisibility: .visible) {
            Button("Leave", role: .destructive, action: onExit)
            Button("Keep playing", role: .cancel) {}
        }
    }

    /// The pixel board when its art is in the bundle and the player has not
    /// switched to the plain plan.
    @ViewBuilder private var board: some View {
        if pixelBoard && AlibiPixelArt.shared.isAvailable {
            AlibiPixelBoardView(game: game)
        } else {
            AlibiBoardView(game: game)
        }
    }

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

    /// The pixel board's height for a width; the plain plan is square.
    private func boardHeight(width: CGFloat) -> CGFloat {
        pixelBoard && AlibiPixelArt.shared.isAvailable
            ? width * AlibiPixelBoardView.aspect(size: alibi.floor.size)
            : width
    }

    private func sidePanel(width: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            roster(width: width)
            statusLine
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 8, alignment: .top), GridItem(.flexible(), spacing: 8, alignment: .top)],
                    alignment: .leading,
                    spacing: 8
                ) {
                    ForEach(0..<alibi.people, id: \.self) { person in
                        clueCard(person)
                    }
                }
                .padding(.bottom, 8)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// One slot per person. A person waits in their slot until they go on
    /// the map; then the slot is empty, so nobody is ever shown twice.
    /// Every slot is the same square, sized so the whole roster fits one row.
    private func roster(width: CGFloat) -> some View {
        let spacing: CGFloat = 6
        let count = CGFloat(alibi.people)
        let side = max(28, min(60, ((width - spacing * (count - 1)) / count).rounded(.down)))
        return HStack(spacing: spacing) {
            ForEach(0..<alibi.people, id: \.self) { person in
                rosterSlot(person, side: side)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func rosterSlot(_ person: Int, side: CGFloat) -> some View {
        let waiting = game.placement[person] == nil
        let selected = waiting && game.selected == person
        let hinted = game.hint?.person == person
        return Button {
            game.select(person)
        } label: {
            ZStack {
                Rectangle()
                    .fill(selected ? GameAccent.third.color.opacity(0.45) : Color.primary.opacity(waiting ? 0.06 : 0.02))
                Rectangle()
                    .strokeBorder(
                        hinted ? GameAccent.third.color : AlibiInk.color.opacity(waiting ? 0.9 : 0.2),
                        style: StrokeStyle(lineWidth: hinted || selected ? 2.5 : 1.5, dash: waiting ? [] : [3, 3])
                    )
                if waiting {
                    PersonGlyph(alibi: alibi, person: person, size: side * 0.84, pixel: showsPixel)
                        .offset(y: selected ? -4 : 0)
                }
            }
            .frame(width: side, height: side)
        }
        .buttonStyle(.plain)
        .disabled(!waiting || game.phase != .placing)
        .accessibilityLabel(waiting ? alibi.names[person] : "\(alibi.names[person]), on the map")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The hint, a broken rule, or how to play, in that order.
    private var statusLine: some View {
        let text: String
        var color: Color = .secondary
        if let hint = game.hint {
            text = hint.showsCell ? hint.text : hint.text + " Tap the bulb again to see where."
            color = .primary
        } else if let conflict = game.conflictText {
            text = conflict
            color = GameAccent.danger.color
        } else if noHint {
            text = "No hint left to give."
        } else if let person = game.selected {
            text = "Tap a cell to put \(alibi.names[person]) there."
        } else {
            text = "Pick someone from the roster, then a cell. Tap an empty cell to cross it out. Hold a cell to clear it."
        }
        return Text(text)
            .font(.footnote)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// A person's page of the case file: their sprite and name, then
    /// their clues. Tap it to pick the person up.
    private func clueCard(_ person: Int) -> some View {
        let selected = game.selected == person
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                PersonGlyph(alibi: alibi, person: person, size: 26, pixel: showsPixel)
                Text(alibi.names[person])
                    .font(.system(.subheadline, design: .monospaced, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if person == alibi.victim {
                    Text("VICTIM")
                        .font(.system(.caption2, design: .monospaced, weight: .bold))
                        .foregroundStyle(GameAccent.danger.color)
                }
                Spacer(minLength: 0)
            }
            ForEach(Array(alibi.clues[person].enumerated()), id: \.offset) { _, clue in
                Text(alibi.text(clue, of: person))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Rectangle().fill(Color.primary.opacity(selected ? 0.1 : 0.04)))
        .overlay(
            Rectangle().strokeBorder(selected ? GameAccent.third.color : AlibiInk.color.opacity(0.25), lineWidth: selected ? 2.5 : 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { game.select(person) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Accusation and end

    private var accuseCard: some View {
        ZStack {
            Color.black.opacity(0.3).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("Who did it?")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                Text("The murderer is the only other person in \(alibi.names[alibi.victim])'s room.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120))], spacing: 10) {
                    ForEach((0..<alibi.people).filter { $0 != alibi.victim }, id: \.self) { suspect in
                        Button {
                            if game.accuse(suspect) {
                                GameAudio.shared.play(.completion)
                            } else {
                                GameAudio.shared.play(.mismatch)
                            }
                        } label: {
                            Text(alibi.names[suspect])
                        }
                        .buttonStyle(.game(.secondary, tint: .second, size: .compact))
                    }
                }
                if let message = game.accusationMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(GameAccent.danger.color)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(24)
            .frame(maxWidth: 380)
            .glassPanel(cornerRadius: 24)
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
                    .font(.system(size: 32, weight: .black, design: .rounded))
                Text("\(alibi.names[alibi.murderer]) did it.")
                    .font(.headline)
                Text(TimeFormat.clock(game.elapsed()))
                    .font(.system(size: 40, weight: .black, design: .rounded))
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
            .glassPanel(cornerRadius: 24)
            .padding(24)
        }
        .transition(.opacity)
    }
}

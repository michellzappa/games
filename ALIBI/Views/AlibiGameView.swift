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
            VStack(spacing: 12) {
                chrome
                if wide {
                    HStack(alignment: .top, spacing: 20) {
                        board
                            .frame(maxWidth: proxy.size.height * 0.85)
                        sidePanel
                    }
                    .padding(.horizontal, 20)
                } else {
                    board
                        .padding(.horizontal, 12)
                    sidePanel
                        .padding(.horizontal, 16)
                }
            }
            .padding(.vertical, 12)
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
            VStack(spacing: 2) {
                Text(game.level.title)
                    .font(.headline)
                TimelineView(.periodic(from: .now, by: 0.5)) { _ in
                    Text(TimeFormat.clock(game.elapsed()))
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .monospacedDigit()
                }
            }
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

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            tray
            statusLine
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(0..<alibi.people, id: \.self) { person in
                        clueRow(person)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var tray: some View {
        HStack(spacing: 8) {
            ForEach(0..<alibi.people, id: \.self) { person in
                Button {
                    game.select(person)
                } label: {
                    PersonToken(
                        name: alibi.names[person],
                        color: AlibiPalette.person(person, of: alibi.people),
                        size: 34,
                        isSelected: game.selected == person,
                        isConflict: game.conflictPeople.contains(person),
                        isHinted: game.hint?.person == person
                    )
                    .opacity(game.placement[person] == nil ? 1 : 0.4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(alibi.names[person])\(game.placement[person] == nil ? "" : ", placed")")
            }
        }
        .frame(maxWidth: .infinity)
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
            text = "Pick a person, then a cell. Tap an empty cell to cross it out. Hold a cell to clear it."
        }
        return Text(text)
            .font(.footnote)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func clueRow(_ person: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            PersonToken(name: alibi.names[person], color: AlibiPalette.person(person, of: alibi.people), size: 26)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(alibi.names[person]).font(.subheadline.weight(.bold))
                    if person == alibi.victim {
                        Text("victim")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(GameAccent.danger.color)
                    }
                }
                ForEach(Array(alibi.clues[person].enumerated()), id: \.offset) { _, clue in
                    Text(alibi.text(clue, of: person))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(game.selected == person ? 0.1 : 0.04))
        )
        .onTapGesture { game.select(person) }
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

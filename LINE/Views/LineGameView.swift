import SwiftUI

/// Grey box: the rule on one portrait screen, no art yet.
/// Legal placements glow; an illegal tap does nothing.
struct LineGameView: View {
    @State private var state = LineState(seed: 42)
    @State private var selectedRackIndex: Int?
    @State private var rng = LineRNG(seed: 7)
    private let ai = LineAI(noise: 1.2)

    private var legalBaseIDs: Set<Int> {
        guard let selectedRackIndex else { return [] }
        return Set(state.legalMoves.compactMap { move in
            if case .place(let index, let baseID) = move, index == selectedRackIndex {
                return baseID
            }
            return nil
        })
    }

    private var canCapture: Bool {
        guard let selectedRackIndex else { return false }
        return state.legalMoves.contains(.captureHeadquarters(rackIndex: selectedRackIndex))
    }

    var body: some View {
        VStack(spacing: 12) {
            header
            board
            rack
        }
        .padding()
        .background(Color(red: 0.12, green: 0.09, blue: 0.13))
    }

    private var header: some View {
        HStack {
            Text("LINE").font(.headline).foregroundStyle(.white)
            Spacer()
            Text("★ \(state.medals[.teal] ?? 0) — \(state.medals[.red] ?? 0)")
                .foregroundStyle(.yellow)
            Button("New") {
                state = LineState(seed: rng.next())
                selectedRackIndex = nil
            }
        }
    }

    private var board: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(Array(state.board.links.keys.sorted()), id: \.self) { id in
                    ForEach(state.board.links[id] ?? [], id: \.self) { other in
                        if id < other,
                           let a = state.board.base(id),
                           let b = state.board.base(other) {
                            Path { path in
                                path.move(to: point(a, in: geo.size))
                                path.addLine(to: point(b, in: geo.size))
                            }
                            .stroke(.white.opacity(0.25), lineWidth: 3)
                        }
                    }
                }
                headquarters(player: .red, in: geo.size)
                headquarters(player: .teal, in: geo.size)
                ForEach(state.board.bases) { base in
                    baseView(base)
                        .position(point(base, in: geo.size))
                }
                if let outcome = state.outcome {
                    Text(outcomeText(outcome))
                        .font(.title2.bold())
                        .padding()
                        .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(.white)
                }
            }
        }
    }

    private func point(_ base: LineBase, in size: CGSize) -> CGPoint {
        CGPoint(x: base.x * size.width, y: base.y * size.height)
    }

    private func headquarters(player: LinePlayer, in size: CGSize) -> some View {
        let isEnemy = player == .red
        return Button {
            guard isEnemy, canCapture, let selectedRackIndex else { return }
            play(.captureHeadquarters(rackIndex: selectedRackIndex))
        } label: {
            Text("♜")
                .font(.largeTitle)
                .foregroundStyle(isEnemy ? .red : .teal)
                .padding(6)
                .background(
                    Circle().stroke(canCapture && isEnemy ? .yellow : .clear, lineWidth: 3)
                )
        }
        .position(x: size.width / 2, y: isEnemy ? size.height * 0.04 : size.height * 0.98)
    }

    private func baseView(_ base: LineBase) -> some View {
        let occupant = state.occupants[base.id]
        let legal = legalBaseIDs.contains(base.id)
        return Button {
            guard legal, let selectedRackIndex else { return }
            play(.place(rackIndex: selectedRackIndex, baseID: base.id))
        } label: {
            ZStack {
                Circle()
                    .fill(occupant == nil ? Color.gray.opacity(0.5)
                          : occupant!.player == .teal ? Color.teal : Color.red)
                    .frame(width: 44, height: 44)
                    .overlay(Circle().stroke(legal ? .yellow : .black.opacity(0.4),
                                             lineWidth: legal ? 3 : 1))
                if let occupant {
                    Text("\(occupant.strength)")
                        .font(.headline)
                        .foregroundStyle(.white)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var rack: some View {
        HStack(spacing: 8) {
            ForEach(Array((state.racks[.teal] ?? []).enumerated()), id: \.offset) { index, strength in
                Button {
                    selectedRackIndex = selectedRackIndex == index ? nil : index
                } label: {
                    Text("\(strength)")
                        .font(.title3.bold())
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(Color.teal))
                        .overlay(Circle().stroke(selectedRackIndex == index ? .yellow : .clear,
                                                 lineWidth: 3))
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Button("Draw 2") { play(.draw) }
                .disabled(!state.legalMoves.contains(.draw) || state.turn != .teal)
        }
    }

    private func play(_ move: LineMove) {
        guard state.turn == .teal, state.apply(move) else { return }
        selectedRackIndex = nil
        // Red replies immediately in the grey box.
        if state.outcome == nil, let reply = ai.move(in: state, rng: &rng) {
            state.apply(reply)
        }
    }

    private func outcomeText(_ outcome: LineOutcome) -> String {
        switch outcome {
        case .headquarters(let winner):
            return winner == .teal ? "You took the castle" : "Your castle fell"
        case .medals(let winner):
            return winner == .teal ? "You win on stars" : "Red wins on stars"
        case .exhausted(let winner):
            return winner == .teal ? "You win" : winner == .red ? "Red wins" : "Draw"
        }
    }
}

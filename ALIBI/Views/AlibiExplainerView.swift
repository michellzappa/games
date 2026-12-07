import GameShell
import SwiftUI

/// The idea behind ALIBI: each clue removes cells, the house rules remove
/// more, and a short list of reasoning steps solves every case. The steps
/// shown are the solver's own, the same ones the hint uses.
struct AlibiExplainerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var shown = 0

    private let alibi: AlibiCase
    private let solver: AlibiSolver
    private let steps: [AlibiSolver.Deduction]

    init() {
        alibi = AlibiLevel.practice(1, size: 5).makeCase()
        solver = AlibiSolver(alibi)
        steps = solver.solve().steps
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    section("01 / cells", "Every clue rules out cells") {
                        TutorialText.paragraph("At the start anyone could be anywhere. Each clue, each house rule and each placed person crosses cells off someone's list. When a list has one cell left, that is where they were.")
                        board
                        if steps.indices.contains(shown) {
                            Text("Step \(shown + 1) of \(steps.count)")
                                .font(.system(.caption, design: .monospaced, weight: .bold))
                                .foregroundStyle(.secondary)
                            Text(solver.text(steps[shown]))
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        HStack(spacing: 12) {
                            Button("Next step") { shown = min(shown + 1, steps.count - 1) }
                                .buttonStyle(.game(.secondary, tint: .second, size: .inline))
                                .disabled(shown >= steps.count - 1)
                            Button("Start over") { shown = 0 }
                                .buttonStyle(.game(.quiet, size: .inline))
                        }
                    }

                    section("02 / three kinds of step", "What the hint knows") {
                        TutorialText.ruleRow("1.square", "Direct", "Read a clue and cross off where it is false. A person with one cell left takes their row and column. A row only one person can reach is theirs.")
                        TutorialText.ruleRow("2.square", "Combined", "A person who must be in one row keeps everyone else out of it. Two people in one clue limit each other. Count who can still fit in the victim's room.")
                        TutorialText.ruleRow("3.square", "Deeper", "A group of people who fill as many rows as there are of them closes those rows to everyone else. And a what-if: if someone stood here, would another person have nowhere to go?")
                        TutorialText.paragraph("Cottage cases need only direct steps. Manor cases can need combined steps. Grand Hotel cases need combined steps at least, and some need deeper ones.")
                    }

                    section("03 / one answer", "No case needs a guess") {
                        TutorialText.paragraph("The phone builds every case from a seed and runs it through this same solver. A case that logic alone cannot solve to exactly one answer is thrown away and built again. The hint is the solver's next step, so it never guesses either.")
                    }
                }
                .padding(24)
            }
            .background(Appearance.shared.gameBackground)
            .navigationTitle("The idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    /// The plan after the shown step: placed people stand, and the cells
    /// still open to the step's person are lit.
    private var board: some View {
        var domains = solver.start
        for step in steps.prefix(shown + 1) { solver.apply(step, to: &domains) }
        let subject = steps.indices.contains(shown) ? steps[shown].subject : nil
        let figures = (0..<alibi.people).compactMap { person -> AlibiScene.Figure? in
            guard domains[person].nonzeroBitCount == 1 else { return nil }
            let isVictim = person == alibi.victim
            return AlibiScene.Figure(
                cell: domains[person].trailingZeroBitCount,
                sprite: isVictim ? AlibiPixelArt.lying : AlibiPixelArt.sprite(for: alibi.names[person]),
                lying: isVictim
            )
        }
        let lit = subject.map { domains[$0].nonzeroBitCount > 1 ? domains[$0] : 0 } ?? 0
        let width: CGFloat = 280
        return AlibiPixelBoardView(scene: AlibiScene(floor: alibi.floor, figures: figures, highlight: lit))
            .frame(width: width, height: width * AlibiPixelBoardView.aspect(size: alibi.size))
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)
    }

    private func section<Content: View>(_ eyebrow: String, _ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(eyebrow.uppercased())
                .font(.system(.caption, design: .monospaced, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.system(.title3, design: .monospaced, weight: .bold))
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .alibiPanel()
    }
}

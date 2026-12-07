import GameShell
import SwiftUI

/// Your record: per pack, cases solved and three-star cases; then hints,
/// wrong accusations and the daily streak, and one line of advice.
struct AlibiPlayStyleView: View {
    @Environment(\.dismiss) private var dismiss
    private let progress = AlibiProgress.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(AlibiPack.allCases) { pack in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pack.name).font(.system(.subheadline, design: .monospaced, weight: .bold))
                                Text(pack.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(progress.solvedCount(in: pack))/\(AlibiPack.levels)")
                                    .font(.system(.title3, design: .monospaced, weight: .bold)).monospacedDigit()
                                Text("\(progress.threeStarCount(in: pack)) with three stars")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(12)
                        .alibiPanel()
                    }
                    HStack(spacing: 12) {
                        metric("Cases solved", "\(progress.solved)")
                        metric("Solved with a hint", "\(progress.hinted)")
                    }
                    HStack(spacing: 12) {
                        metric("Wrong accusations", "\(progress.wrongAccusations)")
                        metric("Best daily streak", "\(progress.dailyBestStreak)")
                    }
                    TutorialText.paragraph(advice)
                }
                .padding(24)
            }
            .background(Appearance.shared.gameBackground)
            .navigationTitle("Play style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private var advice: String {
        let solved = progress.solved
        if solved == 0 { return "Solve a few cases and this screen starts to say something." }
        if progress.wrongAccusations * 3 > solved {
            return "You often name the wrong person. The murderer is the only other person in the victim's room: look there before you choose."
        }
        if progress.hinted * 2 > solved {
            return "You lean on hints. Before you ask, find someone with one clue about a room or a piece of furniture, and cross off every cell where it is false."
        }
        return "You read the clues well. The clock is the only thing left to beat."
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.system(.title3, design: .monospaced, weight: .bold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .alibiPanel()
    }
}

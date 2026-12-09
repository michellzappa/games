import GameShell
import SwiftUI

struct TIDELeaderboardView: View {
    private let stats = TIDEStats.shared

    var body: some View {
        LeaderboardView(boards: TideShore.allCases.map { shore in
            LeaderboardBoard(
                id: TIDELeaderboard.id(for: shore),
                title: shore.name,
                description: "Best score, \(shore.subtitle). Anemones plus tiles left.",
                personalBest: stats.record(for: shore).bestScore.map { "\($0)" }
            )
        }) { _ in
            TIDEEvent.leaderboardViewed.record()
        }
    }
}

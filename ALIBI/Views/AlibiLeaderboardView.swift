import GameShell
import SwiftUI

struct AlibiLeaderboardView: View {
    private let progress = AlibiProgress.shared

    var body: some View {
        LeaderboardView(boards: AlibiPack.allCases.map { pack in
            LeaderboardBoard(
                id: AlibiLeaderboard.id(for: pack),
                title: pack.name,
                description: "Total of your best times over all \(AlibiPack.levels) cases, \(pack.subtitle). A case counts once you solve it without a hint.",
                personalBest: progress.cleanTotal(in: pack).map { TimeFormat.clock(Double($0) / 100) }
            )
        }) { _ in
            AlibiEvent.leaderboardViewed.record()
        }
    }
}

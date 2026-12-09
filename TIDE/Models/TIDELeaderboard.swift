import Foundation
import GameShell

/// One board per shore: best score (anemones plus tiles left), integer,
/// descending. Only a won random pool counts; the daily and practice stay
/// local. The boards exist once `appstore/tide` is set up.
enum TIDELeaderboard {
    static func id(for shore: TideShore) -> String {
        "tide.\(shore.rawValue).score"
    }

    static func score(for game: TideGame) -> GameCenterScore? {
        guard game.status == .won, !game.hintUsed, case .random = game.level.kind else { return nil }
        return GameCenterScore(leaderboardID: id(for: game.shore), value: game.score)
    }
}

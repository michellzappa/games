import Foundation
import GameShell
import GridKit

/// One board per pack: the total of the best unhinted times over all
/// thirty cases, in centiseconds, ascending. A pack enters the board only
/// when every case has an unhinted solve, so the total is a comparable
/// score. The daily is never ranked.
enum AlibiLeaderboard {
    static func id(for pack: AlibiPack) -> String {
        "alibi.\(pack.rawValue).time"
    }

    /// The fastest a person could read and place a whole pack: two seconds
    /// a case.
    static func minimumCentiseconds(for pack: AlibiPack) -> Int {
        AlibiPack.levels * 200
    }

    static func score(for pack: AlibiPack, progress: AlibiProgress = .shared) -> GameCenterScore? {
        guard AlibiPack.houses.contains(pack), let total = progress.cleanTotal(in: pack), total >= minimumCentiseconds(for: pack) else { return nil }
        return GameCenterScore(leaderboardID: id(for: pack), value: total)
    }
}

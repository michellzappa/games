import GameShell

/// ALIBI's activity keys; the Worker whitelists exactly these under `alibi`.
/// `launches` is counted by `TelemetryCoordinator.start()`.
enum AlibiEvent: String {
    case gameStarted = "games_started"
    case gameCompleted = "games_completed"
    case caseSolved = "cases_solved"
    case dailyStarted = "daily_started"
    case dailyCompleted = "daily_completed"
    case hintUsed = "hints_used"
    case tutorialViewed = "tutorial_viewed"
    case leaderboardViewed = "leaderboard_viewed"

    func record() {
        ESTTelemetry.record(key: rawValue)
    }

    /// A case opened: the total, the daily, and for a pack its theme and
    /// size (`theme_<skin id>_started`, `house_<size>_started`), so the
    /// counts say which themes people play before any of them is sold.
    static func started(_ level: AlibiLevel) {
        gameStarted.record()
        switch level.kind {
        case .daily: dailyStarted.record()
        case .pack(let pack, _):
            ESTTelemetry.record(key: "theme_\(pack.theme)_started")
            ESTTelemetry.record(key: "house_\(["small", "medium", "large"][pack.size.rawValue])_started")
        default: break
        }
    }

    static func solved(_ level: AlibiLevel) {
        gameCompleted.record()
        caseSolved.record()
        if case .daily = level.kind { dailyCompleted.record() }
    }
}

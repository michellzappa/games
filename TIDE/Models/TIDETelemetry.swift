import GameShell

/// TIDE's activity keys; the Worker whitelists exactly these under `tide`,
/// plus `shore_<id>_won` and `shore_<id>_lost` by pattern.
enum TIDEEvent: String {
    case gameStarted = "games_started"
    case gameCompleted = "games_completed"
    case dailyStarted = "daily_started"
    case dailyCompleted = "daily_completed"
    case poolWon = "pools_won"
    case poolEbbed = "pools_ebbed"
    case anemoneOpened = "anemones_opened"
    case tileWashed = "tiles_washed"
    case undoUsed = "undos_used"
    case tutorialViewed = "tutorial_viewed"
    case leaderboardViewed = "leaderboard_viewed"

    func record() {
        ESTTelemetry.record(key: rawValue)
    }

    /// Wins and losses per shore: the numbers that retune tile counts.
    static func shore(_ shore: TideShore, won: Bool) {
        ESTTelemetry.record(key: "shore_\(shore.rawValue)_\(won ? "won" : "lost")")
    }
}

import GameShell

/// ALIBI's activity keys; the Worker whitelists exactly these under `alibi`.
/// `launches` is counted by `TelemetryCoordinator.start()`.
enum AlibiEvent: String {
    case gameStarted = "games_started"
    case gameCompleted = "games_completed"
    case caseSolved = "cases_solved"
    case wrongAccusation = "wrong_accusations"
    case hintUsed = "hints_used"
    case tutorialViewed = "tutorial_viewed"
    case leaderboardViewed = "leaderboard_viewed"

    func record() {
        ESTTelemetry.record(key: rawValue)
    }
}

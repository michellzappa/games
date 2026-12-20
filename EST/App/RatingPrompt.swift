import GameShell
import HouseKitCore
import HouseKitUI

/// The one rating prompt of EST. Rules: factory `standards/ratings.md`.
///
/// Satisfaction moment: the game-over screen after a finished solo round (full, Quick 27 or the daily deal). A solo round has no loss: it ends when the deck is cleared.
/// The pacing defaults are the house defaults (3 install days, 5 events, 2 active days,
/// 60-day cooldown, 24 h quiet after an error, 1.5 s settle delay). EST does not tune them.
///
/// The prompt stays silent in a simulator, under XCTest, on CI and in a screenshot run
/// (`ESTTelemetry.isAutomatedRun`). EST has no demo mode.
enum RatingPrompt {
    static let shared = RatingPromptController.native(
        isSuppressed: { ESTTelemetry.isAutomatedRun }
    )
}

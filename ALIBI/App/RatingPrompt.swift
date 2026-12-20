import GameShell
import HouseKitCore
import HouseKitUI

/// The one rating prompt of ALIBI. Rules: factory `standards/ratings.md`.
///
/// Satisfaction moment: the end card after a solved case, once the stamp has landed.
/// The pacing defaults are the house defaults (3 install days, 5 events, 2 active days,
/// 60-day cooldown, 24 h quiet after an error, 1.5 s settle delay). ALIBI does not tune them.
///
/// The prompt stays silent in a simulator, under XCTest, on CI and in a screenshot run
/// (`ESTTelemetry.isAutomatedRun`). ALIBI has no demo mode.
enum RatingPrompt {
    static let shared = RatingPromptController.native(
        isSuppressed: { ESTTelemetry.isAutomatedRun }
    )
}

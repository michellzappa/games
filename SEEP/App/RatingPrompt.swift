import GameShell
import HouseKitCore
import HouseKitUI

/// The one rating prompt of SEEP. Rules: factory `standards/ratings.md`.
///
/// Satisfaction moment: the end card after a won board. A lost board never asks.
/// The pacing defaults are the house defaults (3 install days, 5 events, 2 active days,
/// 60-day cooldown, 24 h quiet after an error, 1.5 s settle delay). SEEP does not tune them.
///
/// The prompt stays silent in a simulator, under XCTest, on CI and in a screenshot run
/// (`ESTTelemetry.isAutomatedRun`). SEEP has no demo mode.
enum RatingPrompt {
    static let shared = RatingPromptController.native(
        isSuppressed: { ESTTelemetry.isAutomatedRun }
    )
}

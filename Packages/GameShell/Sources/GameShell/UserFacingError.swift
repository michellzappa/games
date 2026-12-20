import Foundation

/// A hook for the shell to tell the game that the person saw an error.
/// The game installs one handler in its `App` initializer. The handler feeds
/// the game's rating prompt (`recordError()`), which then stays quiet for a
/// day (factory `standards/ratings.md` §5). The shell never imports the rating
/// prompt itself, so every game keeps one prompt file of its own.
public enum UserFacingError {
    public static var handler: (@Sendable () -> Void)?

    /// Call where the shell shows an error the person did not cause on purpose.
    public static func report() {
        handler?()
    }
}

import SwiftUI

/// The house haptics vocabulary (factory `standards/haptics.md`). A screen
/// plays a haptic by name; only this file maps a name to a platform feel.
/// The system Haptics setting is the only switch: `sensoryFeedback` plays
/// nothing when the person turns it off, so the games have no setting of
/// their own.
public enum Haptic: Equatable, Sendable {
    /// A choice changed: a person or a card picked up.
    case tick
    /// The player adds a mark: a person placed, a cross, a flag.
    case on
    /// The player removes that mark. Undo plays the opposite of the action.
    case off
    /// A press did a real thing at once: a move, a hint, a buzz.
    case tap
    /// A long press took hold, in the game's own handling.
    case hold
    /// Something the player did finished well: a set, a solved case.
    case success
    /// Stop and look: a placement breaks a rule.
    case warning
    /// An action failed at once: a wrong set, a wrong accusation.
    case error

    public var feedback: SensoryFeedback {
        switch self {
        case .tick: .selection
        case .on: .impact(flexibility: .soft, intensity: 0.8)
        case .off: .impact(flexibility: .solid, intensity: 0.4)
        case .tap: .impact(weight: .light)
        case .hold: .impact(weight: .heavy)
        case .success: .success
        case .warning: .warning
        case .error: .error
        }
    }
}

/// A haptic fired from an action with no state to watch: the model sets
/// it, the view watches the count.
public struct HapticPulse: Equatable, Sendable {
    public private(set) var haptic: Haptic?
    public private(set) var count = 0

    public init() {}

    public mutating func play(_ haptic: Haptic) {
        self.haptic = haptic
        count += 1
    }
}

extension View {
    /// Plays `haptic` each time `trigger` changes.
    public func haptic<T: Equatable>(_ haptic: Haptic, trigger: T) -> some View {
        sensoryFeedback(haptic.feedback, trigger: trigger)
    }

    /// Plays the haptic `choose` returns for a change of `trigger`, or none.
    public func haptic<T: Equatable>(trigger: T, _ choose: @escaping (_ old: T, _ new: T) -> Haptic?) -> some View {
        sensoryFeedback(trigger: trigger) { old, new in choose(old, new)?.feedback }
    }

    /// Plays each haptic a model pulses.
    public func haptic(_ pulse: HapticPulse) -> some View {
        sensoryFeedback(trigger: pulse) { _, new in new.haptic?.feedback }
    }
}

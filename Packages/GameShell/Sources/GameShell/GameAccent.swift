import SwiftUI

/// A small palette vocabulary for reusable game chrome. The tokens describe a
/// position in a game's palette rather than a particular card attribute, so
/// buttons and shared screens do not depend on EST's `Card.Tint` type.
public enum GameAccent: CaseIterable {
    case first
    case second
    case third
    case danger

    /// The three identity positions, in palette order. `danger` is feedback,
    /// not identity.
    public static let identity: [GameAccent] = [.first, .second, .third]

    /// The installed `GameLook` wins over the theme palette.
    public var color: Color {
        GameLook.current.accent(self)?.color ?? Appearance.shared.theme.color(for: self)
    }

    public var highlight: Color {
        GameLook.current.accent(self)?.highlight ?? Appearance.shared.theme.highlight(for: self)
    }

    public var gradient: LinearGradient {
        LinearGradient(
            colors: [highlight, color],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

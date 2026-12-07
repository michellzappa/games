import SwiftUI
import UIKit

/// A game's own visual identity inside the shared shell. The shell keeps
/// one button vocabulary, one accent vocabulary and one background; a game
/// installs a look to change what those tokens resolve to, never by
/// writing its own buttons or colours.
///
/// A game with no look (EST) keeps the theme palette, the rounded glass
/// buttons and the system background. Install the look in the `App`
/// initializer, next to `GameIdentity.install(_:)`.
public struct GameLook: Sendable {
    public enum Buttons: Sendable {
        /// Rounded corners, a gradient fill and a glow (EST).
        case rounded
        /// Square corners, a hard outline and a hard drop that the button
        /// sinks into when pressed. For pixel-art games.
        case pixel
    }

    /// Colour and highlight for the three identity accents, in
    /// `GameAccent.identity` order. Nil keeps the theme palette.
    public var accents: [(color: UIColor, highlight: UIColor)]?
    /// The screen surface, light and dark. Nil keeps the system background.
    public var background: (light: UIColor, dark: UIColor)?
    /// The outline and hard drop of a pixel button.
    public var ink: UIColor
    public var buttons: Buttons
    public var fontDesign: Font.Design
    /// False for a game whose look owns its colours: Settings hides the
    /// theme picker and the warm background, and the supporter screens
    /// stop offering the Dusk colours.
    public var hasThemes: Bool

    public init(
        accents: [(color: UIColor, highlight: UIColor)]? = nil,
        background: (light: UIColor, dark: UIColor)? = nil,
        ink: UIColor = .black,
        buttons: Buttons = .rounded,
        fontDesign: Font.Design = .rounded,
        hasThemes: Bool = true
    ) {
        self.accents = accents
        self.background = background
        self.ink = ink
        self.buttons = buttons
        self.fontDesign = fontDesign
        self.hasThemes = hasThemes
    }

    public static let standard = GameLook()

    /// The look of the running game: `standard` until a game installs one.
    public static var current: GameLook { installed ?? .standard }

    public static func install(_ look: GameLook) {
        installed = look
    }

    nonisolated(unsafe) private static var installed: GameLook?

    func accent(_ accent: GameAccent) -> (color: Color, highlight: Color)? {
        guard let accents, let index = GameAccent.identity.firstIndex(of: accent), accents.indices.contains(index) else { return nil }
        return (Color(accents[index].color), Color(accents[index].highlight))
    }
}

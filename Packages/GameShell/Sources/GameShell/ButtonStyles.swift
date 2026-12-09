import SwiftUI

/// EST's one button vocabulary. Every control the player taps outside a Form
/// uses this style, so the game reads as a game and not as a settings screen.
///
/// The style guide, in three rules:
///
/// 1. **One primary per screen.** The filled, glowing button is the action the
///    screen exists for. Everything else is secondary or quiet.
/// 2. **Tints come from the game palette**, never from the system accent. The
///    first three accents follow EST's card palette, while a future game can
///    map the same tokens to its own visual identity.
/// 3. **A row is one size.** Buttons stretch to equal widths, so no row ever
///    tapers or wraps its label.
///
/// Do not use `.bordered` or `.borderedProminent` in the game UI. Settings is
/// a Form and keeps native list rows on purpose.
public struct GameButtonStyle: ButtonStyle {
    public enum Role {
        /// The action the screen wants. Filled with the tint gradient, lit
        /// with a glow of its own color.
        case primary
        /// A real alternative on the same screen. Glass surface, tinted label.
        case secondary
        /// Exits, back steps, and asides. No surface, no glow.
        case quiet
    }

    public enum Size {
        case large, medium, compact
        /// A fixed square for a lone glyph, and a label-width button for
        /// asides. Neither stretches to fill its row.
        case icon, inline

        public var height: CGFloat {
            switch self {
            case .large: 58
            case .medium: 50
            case .compact: 46
            case .icon: 46
            case .inline: 38
            }
        }

        /// Semantic text styles scale with the user's preferred text size.
        /// The previous point-size fonts kept the game controls fixed at
        /// every Dynamic Type setting, which made Larger Text ineffective.
        public var font: Font {
            let design = GameLook.current.fontDesign
            return switch self {
            case .large: .system(.title3, design: design, weight: .bold)
            case .medium, .icon: .system(.body, design: design, weight: .bold)
            case .compact: .system(.subheadline, design: design, weight: .bold)
            case .inline: .system(.footnote, design: design, weight: .bold)
            }
        }
    }

    public var role: Role = .secondary
    public var tint: GameAccent = .second
    public var size: Size = .medium

    @ViewBuilder
    public func makeBody(configuration: Configuration) -> some View {
        switch GameLook.current.buttons {
        case .rounded: Surface(configuration: configuration, role: role, tint: tint, size: size)
        case .pixel: PixelSurface(configuration: configuration, role: role, tint: tint, size: size)
        }
    }

    /// Modern-indie button look used by ALIBI: soft continuous corners, subtle
    /// top bevel highlight and gentle elevation without heavy drop-block shadows.
    private struct PixelSurface: View {
        let configuration: Configuration
        let role: Role
        let tint: GameAccent
        let size: Size

        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.colorScheme) private var colorScheme
        @ScaledMetric(relativeTo: .body) private var horizontalPadding: CGFloat = 14
        @ScaledMetric(relativeTo: .body) private var verticalPadding: CGFloat = 8

        private var cornerRadius: CGFloat { size == .inline ? 8 : (size == .icon ? 10 : 12) }
        private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: cornerRadius, style: .continuous) }
        private var ink: Color { Color(GameLook.current.ink) }
        private var elevation: CGFloat { role == .quiet ? 0 : 2 }

        var body: some View {
            let pressed = configuration.isPressed && isEnabled
            configuration.label
                .font(size.font)
                .foregroundStyle(labelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, size == .icon ? 0 : horizontalPadding)
                .padding(.vertical, verticalPadding)
                .modifier(SizeModifier(size: size))
                .background(fill)
                .overlay {
                    if role == .primary {
                        shape.strokeBorder(.white.opacity(0.22), lineWidth: 1)
                    }
                    if role != .quiet {
                        shape.strokeBorder(ink.opacity(colorScheme == .dark ? 0.45 : 0.22), lineWidth: 1.25)
                    }
                }
                .offset(y: pressed && elevation > 0 ? 1.5 : 0)
                .background {
                    if elevation > 0 {
                        shape.fill(ink.opacity(colorScheme == .dark ? 0.45 : 0.22)).offset(y: elevation)
                    }
                }
                .shadow(color: elevation > 0 ? ink.opacity(0.10) : .clear, radius: 3, y: 2)
                .padding(.bottom, elevation)
                .contentShape(shape)
                .scaleEffect(pressed ? 0.985 : 1)
                .opacity(isEnabled ? 1 : 0.35)
                .animation(.easeOut(duration: 0.1), value: pressed)
        }

        @ViewBuilder
        private var fill: some View {
            switch role {
            case .primary:
                shape.fill(LinearGradient(colors: [tint.highlight, tint.color], startPoint: .top, endPoint: .bottom))
            case .secondary:
                shape.fill(Appearance.shared.gameBackground)
                    .overlay(shape.fill(tint.color.opacity(colorScheme == .dark ? 0.22 : 0.12)))
            case .quiet:
                shape.fill(tint.color.opacity(0.10))
            }
        }

        private var labelColor: Color {
            switch role {
            case .primary: .white
            case .secondary: .primary
            case .quiet: .secondary
            }
        }
    }

    /// A ButtonStyle cannot read the environment, so the body lives in a view
    /// that can: a disabled button has to look disabled.
    private struct Surface: View {
        public let configuration: Configuration
        public let role: Role
        public let tint: GameAccent
        public let size: Size

        @Environment(\.isEnabled) private var isEnabled
        @ScaledMetric(relativeTo: .body) private var horizontalPadding: CGFloat = 14
        @ScaledMetric(relativeTo: .body) private var verticalPadding: CGFloat = 8

        private var cornerRadius: CGFloat { size.height * 0.32 }
        private var shape: RoundedRectangle {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        }

        public var body: some View {
            let pressed = configuration.isPressed
            configuration.label
                .font(size.font)
                .foregroundStyle(labelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, size == .icon ? 0 : horizontalPadding)
                .padding(.vertical, verticalPadding)
                .modifier(SizeModifier(size: size))
                .background(background)
                .overlay {
                    if role != .primary {
                        shape.strokeBorder(
                            tint.color.opacity(role == .secondary ? 0.40 : 0.16),
                            lineWidth: 1.5
                        )
                    }
                }
                .contentShape(shape)
                .shadow(
                    color: role == .primary ? tint.color.opacity(pressed ? 0.25 : 0.5) : .clear,
                    radius: pressed ? 5 : 12,
                    y: pressed ? 2 : 5
                )
                .scaleEffect(pressed ? 0.96 : 1)
                .opacity(isEnabled ? 1 : 0.35)
                .animation(.spring(duration: 0.22), value: pressed)
        }

        @ViewBuilder
        private var background: some View {
            switch role {
            case .primary:
                shape.fill(tint.gradient)
            case .secondary:
                Color.clear.glassPanel(cornerRadius: cornerRadius)
            case .quiet:
                shape.fill(tint.color.opacity(0.08))
            }
        }

        private var labelColor: Color {
            switch role {
            case .primary: .white
            case .secondary: tint.color
            case .quiet: .secondary
            }
        }
    }

    /// Every size but `.icon` stretches, so buttons in a row end up equal.
    /// The height is a minimum instead of a fixed frame: at larger Dynamic
    /// Type sizes the semantic label gets enough vertical room to stay
    /// legible rather than being clipped.
    private struct SizeModifier: ViewModifier {
        public let size: Size

        public func body(content: Content) -> some View {
            switch size {
            case .icon:
                content.frame(minWidth: size.height, minHeight: size.height)
            case .inline:
                content.frame(minHeight: size.height)
            default:
                content.frame(maxWidth: .infinity).frame(minHeight: size.height)
            }
        }
    }
}

public extension ButtonStyle where Self == GameButtonStyle {
    public static func game(
        _ role: GameButtonStyle.Role = .secondary,
        tint: GameAccent = .second,
        size: GameButtonStyle.Size = .medium
    ) -> GameButtonStyle {
        GameButtonStyle(role: role, tint: tint, size: size)
    }
}

/// The one persistent escape hatch inside a game. Keeping this as a shared
/// control makes the action and its hit target identical across game modes;
/// each screen owns the confirmation behavior around it.
public struct GameExitButton: View {
    public let action: () -> Void
    public var accessibilityLabel = "End game"

    public init(accessibilityLabel: String = "End game", action: @escaping () -> Void) {
        self.action = action
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
        }
        .buttonStyle(.game(.quiet, tint: .first, size: .icon))
        .accessibilityLabel(accessibilityLabel)
    }
}

/// Turns the card symbols to face another player on a shared device. Every
/// tap is a quarter turn, on every screen: half a turn moves only triangles
/// and the three-symbol arrangement, so it reads as almost nothing. Paired
/// with `GameExitButton` in the opposite corner of the same chrome row.
public struct GameFlipButton: View {
    public static let step = Angle.degrees(90)
    public let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.clockwise.circle.fill")
        }
        .buttonStyle(.game(.quiet, tint: .second, size: .icon))
        .accessibilityLabel("Turn the table")
        .accessibilityHint("Rotates the cards a quarter turn")
    }
}

#Preview {
    VStack(spacing: 12) {
        Button("Solo 81") {}
            .buttonStyle(.game(.primary, tint: .second, size: .large))
        HStack(spacing: 12) {
            Button("Quick 27") {}
                .buttonStyle(.game(.secondary, tint: .third, size: .large))
            Button("Duel") {}
                .buttonStyle(.game(.secondary, tint: .first, size: .large))
        }
        HStack(spacing: 12) {
            Button("Rules") {}
                .buttonStyle(.game(.quiet, size: .compact))
            Button("Leaderboard") {}
                .buttonStyle(.game(.quiet, size: .compact))
            Button {} label: { Image(systemName: "gearshape") }
                .buttonStyle(.game(.quiet, size: .icon))
        }
        Button("Disabled") {}
            .buttonStyle(.game(.primary, size: .medium))
            .disabled(true)
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}

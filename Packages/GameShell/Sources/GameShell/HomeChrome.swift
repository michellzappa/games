import SwiftUI

/// Home keeps three secondary controls in every game: Help, Leaderboards
/// and Settings (MZ, 2026-12-09). Help is one control for both ways to
/// learn the game: the tutorial and the explainer.
public struct HelpMenu: View {
    private let onHowToPlay: () -> Void
    private let onIdea: () -> Void

    public init(onHowToPlay: @escaping () -> Void, onIdea: @escaping () -> Void) {
        self.onHowToPlay = onHowToPlay
        self.onIdea = onIdea
    }

    public var body: some View {
        Menu {
            Button("How to play", systemImage: "hand.tap", action: onHowToPlay)
            Button("The idea", systemImage: "lightbulb", action: onIdea)
        } label: {
            Label("Help", systemImage: "questionmark.circle")
        }
    }
}

/// The Play style row in a game's Settings, Data section. It owns the
/// sheet, so a game passes only its own play-style screen.
public struct PlayStyleSettingsRow<Destination: View>: View {
    @State private var isPresented = false
    private let destination: () -> Destination

    public init(@ViewBuilder destination: @escaping () -> Destination) {
        self.destination = destination
    }

    public var body: some View {
        Button {
            isPresented = true
        } label: {
            HStack {
                Text("Your play style")
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chart.bar.xaxis")
                    .foregroundStyle(.secondary)
            }
        }
        .sheet(isPresented: $isPresented, content: destination)
    }
}

public extension View {
    /// Help, Leaderboards and Settings as icons in the top bar, in that
    /// order, in every game. A NavigationStack only for its toolbar: the
    /// system places the icons under the status bar, clear of the camera,
    /// and in the side rail on iPhone Duo. Apply it to the whole home
    /// screen, after its background.
    func homeToolbar(
        onHowToPlay: @escaping () -> Void,
        onIdea: @escaping () -> Void,
        onLeaderboards: @escaping () -> Void,
        onSettings: @escaping () -> Void
    ) -> some View {
        NavigationStack {
            self
                .toolbarBackground(.hidden, for: .navigationBar)
                .tint(GameAccent.third.color)
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        HelpMenu(onHowToPlay: onHowToPlay, onIdea: onIdea)
                        Button("Leaderboards", systemImage: "trophy", action: onLeaderboards)
                        Button("Settings", systemImage: "gearshape", action: onSettings)
                    }
                }
        }
    }
}

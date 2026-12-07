import GameShell
import SwiftUI

/// EST's settings: the shell Form plus the card fill, game options and data.
/// Community is the shell's row.
struct ESTSettingsView: View {
    @Bindable private var cardAppearance = CardAppearance.shared
    @AppStorage("immersiveGameMode") private var immersiveGameMode = true
    @AppStorage("showSoloTimer") private var showSoloTimer = true
    @AppStorage("keepScreenAwake") private var keepScreenAwake = false
    @AppStorage("bestSoloTime") private var bestSoloTime: Double = 0
    @AppStorage("bestQuickTime") private var bestQuickTime: Double = 0
    @State private var showResetStatsConfirmation = false
    @State private var showPlayStyle = false

    private static let about = SettingsAbout(
        description: "A free, open-source iPhone game by Michell Zappa at Centaur Labs, inspired by SET.",
        sourceCodeURL: URL(string: "https://github.com/michellzappa/games")!
    )

    var body: some View {
        SettingsView(about: Self.about, confetti: { AnyView(ConfettiView.cards()) }) {
            fillSection
        } game: {
            gameSection
            dataSection
        } afterPrivacy: {
        }
        .sheet(isPresented: $showPlayStyle) {
            PlayStyleView()
        }
        .confirmationDialog(
            "Reset local stats?",
            isPresented: $showResetStatsConfirmation,
            titleVisibility: .visible
        ) {
            Button("Reset stats", role: .destructive) {
                bestSoloTime = 0
                bestQuickTime = 0
                PlayerStats.shared.reset()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes personal bests and private learning stats from this device.")
        }
    }

    private var fillSection: some View {
        Section("Fill") {
            Picker("Fill style", selection: $cardAppearance.fillStyle) {
                ForEach(CardAppearance.FillStyle.allCases, id: \.self) { style in
                    Text(style.name).tag(style)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 12) {
                CardView(card: Card(count: 1, tint: .red, symbol: .circle, fill: .translucent))
                CardView(card: Card(count: 2, tint: .blue, symbol: .square, fill: .translucent))
                CardView(card: Card(count: 3, tint: .yellow, symbol: .triangle, fill: .translucent))
            }
            .frame(height: 72)
            .frame(maxWidth: .infinity)
        }
    }

    private var gameSection: some View {
        Section("Game") {
            Toggle("Immersive game mode", isOn: $immersiveGameMode)
            Text("Hides the iPhone status bar and Game Center button while playing.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Toggle("Show solo timer", isOn: $showSoloTimer)
            Text("Hides the live clock in Solo 81 and Quick 27 when turned off. Your time is still recorded.")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Toggle("Keep screen awake", isOn: $keepScreenAwake)
            Text("Prevents the display from sleeping while EST is open.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var dataSection: some View {
        Section("Data") {
            Button {
                showPlayStyle = true
            } label: {
                HStack {
                    Text("Your play style")
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "chart.bar.xaxis")
                        .foregroundStyle(.secondary)
                }
            }

            Button("Reset local stats", role: .destructive) {
                showResetStatsConfirmation = true
            }
            Text("Clears personal bests and private play-style stats on this device. Game Center scores are not affected.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

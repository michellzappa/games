import GameShell
import SwiftUI

struct TIDESettingsView: View {
    @AppStorage("immersiveGameMode") private var immersiveGameMode = true
    @AppStorage("keepScreenAwake") private var keepScreenAwake = false
    @State private var showReset = false

    private static let about = SettingsAbout(
        description: "A free, open-source tile puzzle by Michell Zappa at Centaur Labs.",
        sourceCodeURL: URL(string: "https://github.com/michellzappa/games")!
    )

    var body: some View {
        SettingsView(about: Self.about) {
        } game: {
            Section("Game") {
                Toggle("Immersive game mode", isOn: $immersiveGameMode)
                Text("Hides the status bar while playing.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Toggle("Keep screen awake", isOn: $keepScreenAwake)
            }
            Section("Data") {
                PlayStyleSettingsRow { TIDEPlayStyleView() }
                Button("Reset local stats", role: .destructive) { showReset = true }
                Text("Clears best scores, open shores and streaks on this device. Game Center scores are not affected.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } afterPrivacy: {
        }
        .confirmationDialog("Reset local stats?", isPresented: $showReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { TIDEStats.shared.reset() }
            Button("Cancel", role: .cancel) {}
        }
    }
}

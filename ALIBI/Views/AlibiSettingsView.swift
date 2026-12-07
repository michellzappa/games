import GameShell
import SwiftUI

struct AlibiSettingsView: View {
    @AppStorage("immersiveGameMode") private var immersiveGameMode = true
    @AppStorage("keepScreenAwake") private var keepScreenAwake = false
    @AppStorage("alibiPixelBoard") private var pixelBoard = true
    @AppStorage("alibiGrid") private var grid = true
    @AppStorage(AlibiSkin.storageKey) private var skin = AlibiSkin.classic.id
    @State private var showReset = false

    private static let about = SettingsAbout(
        description: "A free, open-source murder-mystery logic puzzle by Michell Zappa at Centaur Labs.",
        sourceCodeURL: URL(string: "https://github.com/michellzappa/games")!
    )

    var body: some View {
        SettingsView(about: Self.about) {
        } game: {
            Section("House style") {
                Picker("Setting", selection: $skin) {
                    ForEach(AlibiSkin.all) { Text($0.title).tag($0.id) }
                }
                Text("The same cases, drawn and told in another place. Starts with the next case you open.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Game") {
                Toggle("Pixel house", isOn: $pixelBoard)
                Text("Off shows the plain plan: flat rooms, symbols and lettered tokens.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Toggle("Grid", isOn: $grid)
                Text("Faint lines between cells on the pixel house.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Toggle("Immersive game mode", isOn: $immersiveGameMode)
                Text("Hides the status bar while you play.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Toggle("Keep screen awake", isOn: $keepScreenAwake)
            }
            Section("Data") {
                Button("Reset local progress", role: .destructive) { showReset = true }
                Text("Clears solved cases, best times, stars, streaks and play-style counts on this device. Game Center scores are not affected.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } afterPrivacy: {
        }
        .confirmationDialog("Reset local progress?", isPresented: $showReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { AlibiProgress.shared.reset() }
            Button("Cancel", role: .cancel) {}
        }
    }
}

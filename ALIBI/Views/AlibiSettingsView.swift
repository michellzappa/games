import GameShell
import SwiftUI

struct AlibiSettingsView: View {
    @AppStorage("immersiveGameMode") private var immersiveGameMode = true
    @AppStorage("keepScreenAwake") private var keepScreenAwake = false
    @AppStorage("alibiGrid") private var grid = true
    @AppStorage(AlibiHelpLevel.storageKey) private var helpLevelRaw = AlibiHelpLevel.standard.rawValue
    @State private var showReset = false
    @State private var appIcon = AlibiAppIcon.all[0]
    @State private var showSupport = false
    @Environment(SupportStore.self) private var supportStore

    private var helpLevel: AlibiHelpLevel {
        AlibiHelpLevel(rawValue: helpLevelRaw) ?? .standard
    }

    private var helpLevelBinding: Binding<AlibiHelpLevel> {
        Binding(
            get: { helpLevel },
            set: { helpLevelRaw = $0.rawValue }
        )
    }

    private static let about = SettingsAbout(
        description: "A free, open-source murder-mystery logic puzzle by Michell Zappa at Centaur Labs.",
        sourceCodeURL: URL(string: "https://github.com/michellzappa/games")!
    )

    var body: some View {
        SettingsView(about: Self.about) {
            Section("App icon") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 12)], spacing: 12) {
                    ForEach(AlibiAppIcon.all) { icon in
                        iconButton(icon)
                    }
                }
                .padding(.vertical, 4)
            }
        } game: {
            Section("Game") {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Help level")
                    Picker("Help level", selection: helpLevelBinding) {
                        ForEach(AlibiHelpLevel.allCases) { level in
                            Text(level.title).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    Text(helpLevel.summary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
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
                PlayStyleSettingsRow { AlibiPlayStyleView() }
                Button("Reset local progress", role: .destructive) { showReset = true }
                Text("Clears solved cases, best times, stars, streaks and play-style counts on this device. Game Center scores are not affected.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } afterPrivacy: {
        }
        .onAppear { appIcon = AlibiAppIcon.current }
        .sheet(isPresented: $showSupport) {
            SupportView(confetti: { AnyView(ConfettiView()) })
        }
        .confirmationDialog("Reset local progress?", isPresented: $showReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { AlibiProgress.shared.reset() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func iconButton(_ icon: AlibiAppIcon) -> some View {
        let selected = icon == appIcon
        // The default icon is free; the others open with the support
        // purchase, like the themes they show.
        let open = icon.skin.isOpen(supporter: supportStore.isSupporter)
        return Button {
            guard open else { showSupport = true; return }
            appIcon = icon
            Task { await AlibiAppIcon.set(icon) }
        } label: {
            Image(icon.preview)
                .resizable()
                .interpolation(.none)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(selected ? GameAccent.second.color : .clear, lineWidth: 3)
                }
                .overlay(alignment: .bottomTrailing) {
                    if !open {
                        Image(systemName: "lock.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(5)
                            .background(.black.opacity(0.6), in: Circle())
                            .padding(4)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(open ? icon.title : "\(icon.title), locked. Opens with Support ALIBI.")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

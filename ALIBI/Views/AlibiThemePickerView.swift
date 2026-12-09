import GameShell
import SwiftUI

/// Every theme, the country house first. A theme has its own three houses
/// (small, medium, large) with their own cases; picking one puts them on
/// the title screen. The country house is free and the only ranked theme;
/// the others open with the support purchase. A locked theme shows a lock
/// and opens the support screen.
struct AlibiThemePickerView: View {
    let selected: String
    let onPick: (AlibiSkin) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(SupportStore.self) private var supportStore
    @State private var showSupport = false
    private let progress = AlibiProgress.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(AlibiSkin.all) { skin in
                        let open = skin.isOpen(supporter: supportStore.isSupporter)
                        Button {
                            if open { onPick(skin) } else { showSupport = true }
                        } label: {
                            HStack(spacing: 12) {
                                if let face = AlibiPixelArt.art(for: skin).person(0) {
                                    face.resizable().frame(width: 40, height: 40)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(skin.title)
                                    Text(skin.tagline)
                                        .font(.caption)
                                        .opacity(0.7)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer()
                                if open {
                                    Text("\(solved(skin))/\(AlibiPack.levels * 3)")
                                        .font(.system(.footnote, design: .monospaced, weight: .semibold))
                                        .monospacedDigit()
                                        .opacity(0.8)
                                } else {
                                    Image(systemName: "lock.fill")
                                        .font(.footnote.weight(.bold))
                                        .opacity(0.8)
                                }
                            }
                        }
                        .buttonStyle(.game(skin.id == selected ? .primary : .secondary, tint: .second, size: .large))
                        .accessibilityLabel(open ? "\(skin.title), \(solved(skin)) cases solved" : "\(skin.title), locked. Opens with Support ALIBI.")
                        .accessibilityAddTraits(skin.id == selected ? .isSelected : [])
                    }
                }
                .padding(24)
            }
            .background(Appearance.shared.gameBackground)
            .navigationTitle("Themes")
            .sheet(isPresented: $showSupport) {
                SupportView(confetti: { AnyView(ConfettiView()) })
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func solved(_ skin: AlibiSkin) -> Int {
        AlibiPack.packs(in: skin).reduce(0) { $0 + progress.solvedCount(in: $1) }
    }
}

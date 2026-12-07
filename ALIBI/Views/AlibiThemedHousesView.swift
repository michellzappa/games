import GameShell
import SwiftUI

/// The themed houses: each its own thirty cases, drawn and told in its
/// setting. Free for now; each becomes a purchase later. Never ranked.
struct AlibiThemedHousesView: View {
    let onPlay: (AlibiLevel) -> Void

    @Environment(\.dismiss) private var dismiss
    private let progress = AlibiProgress.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(AlibiPack.themed) { pack in
                        Button {
                            onPlay(.pack(pack, index: progress.nextIndex(in: pack)))
                        } label: {
                            HStack(spacing: 12) {
                                portrait(pack)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(pack.name)
                                    Text(pack.skin.tagline)
                                        .font(.caption)
                                        .opacity(0.7)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer()
                                Text("\(progress.solvedCount(in: pack))/\(AlibiPack.levels)")
                                    .font(.system(.footnote, design: .monospaced, weight: .semibold))
                                    .monospacedDigit()
                                    .opacity(0.8)
                            }
                        }
                        .buttonStyle(.game(.secondary, tint: .second, size: .large))
                        .accessibilityLabel("\(pack.name), \(progress.solvedCount(in: pack)) of \(AlibiPack.levels) solved")
                    }
                }
                .padding(24)
            }
            .background(Appearance.shared.gameBackground)
            .navigationTitle("More houses")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    /// The house's first resident, from its own art.
    @ViewBuilder
    private func portrait(_ pack: AlibiPack) -> some View {
        let art = AlibiPixelArt.art(for: pack.skin)
        if let image = art.person(0) {
            image
                .resizable()
                .frame(width: 36, height: 36)
        }
    }
}

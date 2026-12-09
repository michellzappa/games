import GameShell
import SwiftUI

/// Every theme, the free ones first (country house, ski chalet). Each row
/// shows a small house drawn in that theme. Picking an open theme puts its
/// three houses on the title screen. A locked theme opens a preview: the
/// house at full size, what the theme holds, and the support purchase that
/// opens it. The country house is the only ranked theme.
struct AlibiThemePickerView: View {
    let selected: String
    let onPick: (AlibiSkin) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(SupportStore.self) private var supportStore
    @State private var preview: AlibiSkin?
    @State private var scenes: [String: AlibiScene] = [:]
    private let progress = AlibiProgress.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(AlibiSkin.all) { skin in
                        row(skin)
                    }
                }
                .padding(24)
            }
            .background(Appearance.shared.gameBackground)
            .navigationTitle("Themes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(item: $preview) { skin in
                AlibiThemePreview(skin: skin, scene: scenes[skin.id]) { onPick(skin) }
            }
        }
        .task {
            await supportStore.start()
            for skin in AlibiSkin.all where scenes[skin.id] == nil {
                scenes[skin.id] = AlibiTitleView.scene(for: .now, skin: skin)
            }
        }
    }

    private func row(_ skin: AlibiSkin) -> some View {
        let open = skin.isOpen(supporter: supportStore.isSupporter)
        return Button {
            if open { onPick(skin) } else { preview = skin }
        } label: {
            HStack(spacing: 12) {
                AlibiThemeMap(scene: scenes[skin.id], side: 64)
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
        .accessibilityLabel(open ? "\(skin.title), \(solved(skin)) cases solved" : "\(skin.title), locked. Shows a preview.")
        .accessibilityAddTraits(skin.id == selected ? .isSelected : [])
    }

    private func solved(_ skin: AlibiSkin) -> Int {
        AlibiPack.packs(in: skin).reduce(0) { $0 + progress.solvedCount(in: $1) }
    }
}

/// A theme's house at a given width, or an empty square while it builds.
struct AlibiThemeMap: View {
    let scene: AlibiScene?
    let side: CGFloat

    var body: some View {
        if let scene {
            AlibiPixelBoardView(scene: scene)
                .frame(width: side, height: side * AlibiPixelBoardView.aspect(size: scene.floor.size))
                .accessibilityHidden(true)
        } else {
            Color.clear.frame(width: side, height: side)
        }
    }
}

/// A locked theme, shown before it is bought: the house drawn in it, what
/// it holds, and the purchase that opens it. Buying (or restoring) switches
/// to the theme at once.
private struct AlibiThemePreview: View {
    let skin: AlibiSkin
    let scene: AlibiScene?
    let onUse: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(SupportStore.self) private var store

    private var isWorking: Bool { store.isLoading || store.isPurchasing || store.isRestoring }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    AlibiThemeMap(scene: scene, side: 260)

                    VStack(spacing: 6) {
                        Text(skin.title)
                            .font(.title2.weight(.bold))
                        Text(skin.tagline)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(skin.houses.joined(separator: " · "))
                            .font(.system(.footnote, design: .monospaced, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.top, 2)
                    }
                    .multilineTextAlignment(.center)

                    if store.isSupporter {
                        Button("Play \(skin.title)") { onUse() }
                            .buttonStyle(.game(.primary, tint: .first, size: .large))
                    } else {
                        offer
                    }
                }
                .padding(24)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .background(Appearance.shared.gameBackground)
            .navigationTitle("Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
    }

    private var offer: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Opens with Support ALIBI")
                    .font(.headline)
                ForEach(GameIdentity.current.supportPerks, id: \.text) { perk in
                    Label(perk.text, systemImage: perk.systemImage)
                        .font(.subheadline.weight(.medium))
                }
                if let note = GameIdentity.current.supportNote {
                    Text(note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .alibiPanel()

            Button {
                Task { if await store.purchase() { onUse() } }
            } label: {
                HStack(spacing: 8) {
                    if store.isPurchasing { ProgressView() }
                    Text("Support ALIBI")
                    if let product = store.product {
                        Text("·")
                        Text(product.displayPrice)
                    }
                }
            }
            .buttonStyle(.game(.primary, tint: .first, size: .large))
            .disabled(isWorking || store.product == nil)

            Button {
                Task {
                    await store.restore()
                    if store.isSupporter { onUse() }
                }
            } label: {
                HStack(spacing: 8) {
                    if store.isRestoring { ProgressView() }
                    Text("Restore purchase")
                }
            }
            .buttonStyle(.game(.quiet, size: .compact))
            .disabled(isWorking)

            if let message = store.message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            Text("Paid once. No subscription.")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }
}

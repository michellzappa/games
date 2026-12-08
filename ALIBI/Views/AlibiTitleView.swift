import GameShell
import GridKit
import SwiftUI

struct AlibiTitleView: View {
    let onPlay: (AlibiLevel) -> Void
    let onLeaderboards: () -> Void
    let onSettings: () -> Void
    let onHowToPlay: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showExplainer = false
    @State private var showPlayStyle = false
    @State private var scene = AlibiTitleView.scene(for: .now)
    @State private var showThemes = false
    /// The chosen theme: its three houses show here, and the daily is
    /// drawn in it.
    @AppStorage("alibiTheme") private var themeID = AlibiSkin.classic.id
    private let progress = AlibiProgress.shared
    private var theme: AlibiSkin { AlibiSkin.all.first { $0.id == themeID } ?? .classic }
    private var today: AlibiLevel { .daily(skin: theme) }

    private var dailyDone: Bool {
        if case .daily(let day) = today.kind { return progress.dailySolved(day) }
        return false
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                ScrollView { content }
            } else {
                content
            }
        }
        .background(Appearance.shared.gameBackground)
        .sheet(isPresented: $showExplainer) { AlibiExplainerView() }
        .sheet(isPresented: $showPlayStyle) { AlibiPlayStyleView() }
        .sheet(isPresented: $showThemes) {
            AlibiThemePickerView(selected: themeID) { skin in
                themeID = skin.id
                showThemes = false
            }
        }
        .onAppear { showTheme() }
        .onChange(of: themeID) { showTheme() }
    }

    private var content: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 8)
            PixelText(text: "ALIBI", pixel: 9, color: GameAccent.first.color)
            PixelText(text: "Who was where?", pixel: 2, color: .secondary, shadow: nil)

            if let scene, AlibiPixelArt.shared.isAvailable {
                // Sized like a board in a case: the width sets the scale
                // and the height follows the board's own proportion. A
                // fixed 260 by 240 box shrank the house to the height and
                // pinned it to the left.
                AlibiPixelBoardView(scene: scene)
                    .frame(width: 220, height: 220 * AlibiPixelBoardView.aspect(size: scene.floor.size))
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
            }

            Spacer(minLength: 8)

            VStack(spacing: 12) {
                themeRow

                ForEach(AlibiPack.packs(in: theme)) { pack in
                    Button {
                        onPlay(.pack(pack, index: progress.nextIndex(in: pack)))
                    } label: {
                        HStack(spacing: 12) {
                            swatch(pack)
                            Text(pack.name)
                            Spacer()
                            Text("\(progress.solvedCount(in: pack))/\(AlibiPack.levels)")
                                .font(.system(.footnote, design: .monospaced, weight: .semibold))
                                .monospacedDigit()
                                .opacity(0.8)
                        }
                    }
                    .buttonStyle(.game(pack.size == .small ? .primary : .secondary, tint: pack.size == .medium ? .third : .second, size: .large))
                    .accessibilityLabel("\(pack.name), \(pack.subtitle), \(progress.solvedCount(in: pack)) of \(AlibiPack.levels) solved")
                }

                Button {
                    onPlay(today)
                } label: {
                    Text(dailyDone ? "Daily solved, play again" : "Today's case")
                }
                .buttonStyle(.game(.secondary, tint: .first, size: .large))

                if progress.dailyStreak > 0 {
                    Text("Daily streak: \(progress.dailyStreak)")
                        .font(.system(.caption, design: .monospaced, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

            }

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Button("How to play", action: onHowToPlay)
                    Button("The idea") { showExplainer = true }
                    Button("Play style") { showPlayStyle = true }
                }
                HStack(spacing: 8) {
                    Button("Leaderboards", action: onLeaderboards)
                    Button("Settings", action: onSettings)
                }
            }
            .buttonStyle(.game(.quiet, size: .compact))
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The title draws in the chosen theme: the house, its art and words.
    private func showTheme() {
        AlibiSkin.current = theme
        scene = AlibiTitleView.scene(for: .now)
    }

    /// The theme, and the way to change it. The three houses below are
    /// this theme's.
    private var themeRow: some View {
        Button { showThemes = true } label: {
            HStack(spacing: 10) {
                if let face = AlibiPixelArt.art(for: theme).person(0) {
                    face.resizable().frame(width: 30, height: 30)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Theme").font(.caption2).opacity(0.7)
                    Text(theme.title)
                }
                Spacer()
                Text("Change").font(.system(.footnote, weight: .semibold)).opacity(0.8)
            }
        }
        .buttonStyle(.game(.quiet, size: .large))
        .accessibilityLabel("Theme, \(theme.title)")
        .accessibilityHint("Opens the list of themes.")
    }

    /// A square of the pack's signature floor, from the board art.
    @ViewBuilder
    private func swatch(_ pack: AlibiPack) -> some View {
        let floor: AlibiPixelArt.Floor = [.redCarpet, .ballroom, .marble][pack.size.rawValue]
        let art = AlibiPixelArt.art(for: pack.skin)
        if art.floors.indices.contains(floor.rawValue) {
            Image(decorative: art.floors[floor.rawValue], scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: 26, height: 26)
                .clipped()
                .overlay(Rectangle().strokeBorder(AlibiInk.color, lineWidth: 2))
        }
    }

    /// The title house: a small floor generated from the UTC day, with three
    /// people standing about and one lying on the floor. A new house every
    /// day, and never a case anyone plays, so it gives nothing away.
    static func scene(for date: Date) -> AlibiScene? {
        var generator = SeededGenerator(seed: Seed.daily(date, salt: "alibi.title"))
        let theme = AlibiTheme.all[Int.random(in: 0..<AlibiTheme.all.count, using: &generator)]
        let spec = AlibiGenerator.Spec(size: 5, rooms: 4, theme: theme, minTier: 1, maxTier: 1, attempts: 1)
        for _ in 0..<10 {
            guard let floor = AlibiGenerator.makeFloor(spec, using: &generator) else { continue }
            let spots = floor.standable.cells.shuffled(using: &generator).prefix(4)
            guard spots.count == 4 else { continue }
            let names = theme.names.shuffled(using: &generator)
            let figures = spots.enumerated().map { index, cell in
                AlibiScene.Figure(
                    cell: cell,
                    sprite: index == 0 ? AlibiPixelArt.lying : AlibiPixelArt.sprite(for: names[index]),
                    lying: index == 0
                )
            }
            // The grid on, as in a case, so the title house reads as the same
            // square board of cells (MZ, 2026-12-08).
            return AlibiScene(floor: floor.skinned(.current), figures: figures)
        }
        return nil
    }
}

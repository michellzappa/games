import GameShell
import GridKit
import SwiftUI

struct AlibiTitleView: View {
    let onPlay: (AlibiLevel) -> Void
    let onLeaderboards: () -> Void
    let onSettings: () -> Void
    let onHowToPlay: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(SupportStore.self) private var supportStore
    @State private var showExplainer = false
    @State private var showPlayStyle = false
    @State private var scene = AlibiTitleView.scene(for: .now)
    @State private var showThemes = false
    /// The chosen theme: its three houses show here. The daily has its
    /// own theme of the day.
    @AppStorage("alibiTheme") private var themeID = AlibiSkin.classic.id
    private let progress = AlibiProgress.shared
    /// A theme the player cannot open (the purchase was refunded, or the
    /// store has not loaded yet) shows the country house. The stored choice
    /// stays, so it comes back when the purchase is there.
    private var theme: AlibiSkin {
        let chosen = AlibiSkin.all.first { $0.id == themeID } ?? .classic
        return chosen.isOpen(supporter: supportStore.isSupporter) ? chosen : .classic
    }
    private var today: AlibiLevel { .daily() }

    private var dailyDone: Bool {
        if case .daily(let day) = today.kind { return progress.dailySolved(day) }
        return false
    }

    /// Home asks one thing at a time, as EST's does: the root offers
    /// today's case or the houses; the houses page shows the theme's three.
    private enum Menu { case root, houses }
    @State private var menu: Menu = .root

    var body: some View {
        // A NavigationStack only for its toolbar: the system puts How to
        // play, The idea, Play style, Leaderboards and Settings in the top
        // bar, under the status bar and clear of the camera.
        NavigationStack {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    ScrollView { content }
                } else {
                    content
                }
            }
            .background(Appearance.shared.gameBackground)
            .toolbarBackground(.hidden, for: .navigationBar)
            .tint(GameAccent.third.color)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("How to play", systemImage: "questionmark.circle", action: onHowToPlay)
                    Button("The idea", systemImage: "book") { showExplainer = true }
                    Button("Play style", systemImage: "chart.bar.xaxis") { showPlayStyle = true }
                    Button("Leaderboards", systemImage: "trophy", action: onLeaderboards)
                    Button("Settings", systemImage: "gearshape", action: onSettings)
                }
            }
        }
        .sheet(isPresented: $showExplainer) { AlibiExplainerView() }
        .sheet(isPresented: $showPlayStyle) { AlibiPlayStyleView() }
        .sheet(isPresented: $showThemes) {
            AlibiThemePickerView(selected: theme.id) { skin in
                themeID = skin.id
                showThemes = false
            }
        }
        .onAppear { showTheme() }
        .onChange(of: themeID) { showTheme() }
        .onChange(of: supportStore.isSupporter) { showTheme() }
    }

    /// Two parts, as on EST's home: the hero (name, tagline, today's
    /// house) on the plain background, and every choice in one panel.
    private var content: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            Text("ALIBI")
                .font(.system(size: 46, weight: .black, design: .rounded))
                .tracking(5)
                .foregroundStyle(GameAccent.first.color)
                .shadow(color: AlibiInk.color.opacity(0.22), radius: 1, y: 2)
            Text("Who was where?")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(.secondary)
            if let scene, AlibiPixelArt.shared.isAvailable {
                // Sized like a board in a case: the width sets the scale
                // and the height follows the board's own proportion.
                // Up to 266 points wide; on a short screen it gives way
                // first, so the menu always fits.
                let aspect = AlibiPixelBoardView.aspect(size: scene.floor.size)
                AlibiPixelBoardView(scene: scene)
                    .aspectRatio(1 / aspect, contentMode: .fit)
                    .frame(maxWidth: 266, maxHeight: 266 * aspect)
                    .frame(maxWidth: .infinity)
                    .layoutPriority(-1)
                    .accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            menuPanel
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var menuPanel: some View {
        VStack(spacing: 12) {
            // Back sits in the panel header, next to the choices it leaves.
            HStack(spacing: 10) {
                if menu != .root {
                    Button { menu = .root } label: { Image(systemName: "chevron.backward") }
                        .buttonStyle(.game(.quiet, size: .icon))
                        .accessibilityLabel("Back")
                }
                Text(menu == .root ? "Play" : theme.title)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                Spacer()
                if menu == .houses {
                    Button("Change theme") { showThemes = true }
                        .buttonStyle(.game(.quiet, size: .compact))
                }
            }
            .frame(minHeight: GameButtonStyle.Size.icon.height)
            Group {
                switch menu {
                case .root: rootButtons
                case .houses: houseButtons
                }
            }
            .id(menu)
            .transition(.asymmetric(
                insertion: .move(edge: menu == .root ? .leading : .trailing).combined(with: .opacity),
                removal: .opacity
            ))
        }
        .animation(.spring(duration: 0.35), value: menu)
        .padding(14)
        .alibiPanel()
    }

    @ViewBuilder
    private var rootButtons: some View {
        VStack(spacing: 10) {
            Button { onPlay(today) } label: {
                HStack(spacing: 10) {
                    // The victim, drawn in the theme of the day, as the
                    // houses below show a suspect.
                    if let victim = AlibiPixelArt.art(for: today.skin).person(AlibiPixelArt.lying) {
                        victim.resizable().frame(width: 28, height: 28)
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(dailyDone ? "Daily solved, play again" : "Today's case")
                        Text(today.skin.title)
                            .font(.system(.caption, weight: .semibold))
                            .opacity(0.8)
                    }
                    Spacer()
                    if progress.dailyStreak > 0 {
                        Text("Streak \(progress.dailyStreak)")
                            .font(.system(.footnote, design: .monospaced, weight: .semibold))
                            .opacity(0.8)
                    }
                }
            }
            .buttonStyle(.game(dailyDone ? .secondary : .primary, tint: .first, size: .large))
            Button { menu = .houses } label: {
                HStack(spacing: 10) {
                    if let face = AlibiPixelArt.art(for: theme).person(0) {
                        face.resizable().frame(width: 28, height: 28)
                    }
                    Text("Houses")
                    Spacer()
                    Text(theme.title)
                        .font(.system(.footnote, weight: .semibold))
                        .opacity(0.8)
                    Image(systemName: "chevron.forward").font(.footnote.weight(.bold))
                }
            }
            .buttonStyle(.game(dailyDone ? .primary : .secondary, tint: .second, size: .large))
            .accessibilityLabel("Houses, \(theme.title)")
        }
    }

    private var houseButtons: some View {
        VStack(spacing: 10) {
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
        }
    }

    /// The title draws in the chosen theme: the house, its art and words.
    private func showTheme() {
        AlibiSkin.current = theme
        scene = AlibiTitleView.scene(for: .now)
    }

    /// A square of the pack's signature floor, from the board art.
    @ViewBuilder
    private func swatch(_ pack: AlibiPack) -> some View {
        let floor: AlibiPixelArt.Floor = [.redCarpet, .ballroom, .marble][pack.size.rawValue]
        let art = AlibiPixelArt.art(for: pack.skin)
        if art.floors.indices.contains(floor.rawValue) {
            let swatchShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
            Image(decorative: art.floors[floor.rawValue], scale: 1)
                .interpolation(.none)
                .resizable()
                .frame(width: 26, height: 26)
                .clipShape(swatchShape)
                .overlay(swatchShape.strokeBorder(AlibiInk.color.opacity(0.35), lineWidth: 1))
        }
    }

    /// The title house: a small floor generated from the UTC day, with three
    /// people standing about and one lying on the floor. A new house every
    /// day, and never a case anyone plays, so it gives nothing away.
    static func scene(for date: Date, skin: AlibiSkin? = nil) -> AlibiScene? {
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
            var scene = AlibiScene(floor: floor.skinned(skin ?? .current), figures: figures)
            scene.skin = skin
            return scene
        }
        return nil
    }
}

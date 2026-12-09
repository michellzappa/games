import GameShell
import SwiftUI

struct TIDETitleView: View {
    let onPlay: (TideLevel) -> Void
    let onLeaderboards: () -> Void
    let onSettings: () -> Void
    let onHowToPlay: () -> Void

    @State private var showIdea = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let stats = TIDEStats.shared

    private var today: TideLevel { .daily() }

    private var dailyDone: Bool {
        if case .daily(let day) = today.kind { return stats.dailySolved(day) }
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
        .sheet(isPresented: $showIdea) { TIDEIdeaView() }
    }

    private var content: some View {
        VStack(spacing: 20) {
            Spacer(minLength: 8)
            Text("TIDE")
                .font(.system(size: 72, weight: .black, design: .rounded))
                .tracking(8)
            Text("Match the creatures. Open the anemones.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                ForEach(Creature.allCases) { creature in
                    Circle()
                        .fill(creature.color)
                        .overlay(Circle().strokeBorder(TideInk.color, lineWidth: 2))
                        .frame(width: 26, height: 26)
                }
            }
            .accessibilityHidden(true)

            Spacer(minLength: 8)

            VStack(spacing: 10) {
                Button {
                    onPlay(today)
                } label: {
                    Label(dailyDone ? "Daily Shore done, play again" : "Daily Shore", systemImage: "calendar")
                }
                .buttonStyle(.game(.primary, tint: .second, size: .large))
                if stats.snapshot.dailyStreak > 0 {
                    Text("Daily streak: \(stats.snapshot.dailyStreak)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                ForEach(TideShore.allCases) { shore in
                    shoreButton(shore)
                }
            }

            // Help, Leaderboards, Settings: the same three in every game.
            HStack(spacing: 10) {
                HelpMenu(onHowToPlay: onHowToPlay) { showIdea = true }
                    .menuStyle(.button)
                Button(action: onLeaderboards) { Label("Leaderboards", systemImage: "trophy") }
                Button(action: onSettings) { Label("Settings", systemImage: "gearshape") }
            }
            .buttonStyle(.game(.quiet, size: .compact))
            .padding(.bottom, 16)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func shoreButton(_ shore: TideShore) -> some View {
        let open = stats.isOpen(shore)
        let best = stats.record(for: shore).bestScore
        return Button {
            onPlay(.random(shore))
        } label: {
            HStack {
                Label(shore.name, systemImage: open ? "water.waves" : "lock.fill")
                Spacer()
                if let best {
                    Text("\(best)").font(.footnote.weight(.semibold)).monospacedDigit().opacity(0.8)
                }
            }
        }
        .buttonStyle(.game(.secondary, tint: .third, size: .medium))
        .disabled(!open)
        .accessibilityLabel(open ? "\(shore.name), \(shore.subtitle)" : "\(shore.name), opens after a win on \(shore.previous?.name ?? "")")
    }
}

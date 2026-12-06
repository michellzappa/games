import GameShell
import SwiftUI

struct AlibiTitleView: View {
    let onPlay: (AlibiLevel) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showRules = false
    private let progress = AlibiProgress.shared
    private var today: AlibiLevel { .daily() }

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
        .sheet(isPresented: $showRules) {
            AlibiRulesView { showRules = false }
        }
    }

    private var content: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 12)
            Text("ALIBI")
                .font(.system(size: 72, weight: .black, design: .rounded))
                .tracking(8)
            Text("Who was where?")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                ForEach(Array(["A", "B", "C", "D"].enumerated()), id: \.offset) { index, letter in
                    PersonToken(name: letter, color: AlibiPalette.person(index, of: 4), size: 48)
                }
            }
            .accessibilityHidden(true)

            Spacer(minLength: 12)

            VStack(spacing: 12) {
                ForEach(AlibiPack.allCases) { pack in
                    Button {
                        onPlay(.pack(pack, index: progress.nextIndex(in: pack)))
                    } label: {
                        HStack {
                            Text(pack.name)
                            Spacer()
                            Text("\(progress.solvedCount(in: pack))/\(AlibiPack.levels)")
                                .font(.footnote.weight(.semibold))
                                .monospacedDigit()
                                .opacity(0.8)
                        }
                    }
                    .buttonStyle(.game(pack == .cottage ? .primary : .secondary, tint: pack == .manor ? .third : .second, size: .large))
                    .accessibilityLabel("\(pack.name), \(pack.subtitle), \(progress.solvedCount(in: pack)) of \(AlibiPack.levels) solved")
                }

                Button {
                    onPlay(today)
                } label: {
                    Label(dailyDone ? "Daily solved, play again" : "Today's case", systemImage: "calendar")
                }
                .buttonStyle(.game(.secondary, tint: .first, size: .large))

                if progress.dailyStreak > 0 {
                    Text("Daily streak: \(progress.dailyStreak)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                Button { showRules = true } label: { Label("How to play", systemImage: "questionmark.circle") }
                    .buttonStyle(.game(.quiet, size: .compact))
            }
            .padding(.bottom, 20)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: 480)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

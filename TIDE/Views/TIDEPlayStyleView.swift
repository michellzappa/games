import GameShell
import SwiftUI

struct TIDEPlayStyleView: View {
    @Environment(\.dismiss) private var dismiss
    private let stats = TIDEStats.shared

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(TideShore.allCases) { shore in
                        let r = stats.record(for: shore)
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(shore.name).font(.subheadline.weight(.semibold))
                                Text(shore.subtitle).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(r.bestScore.map { "\($0)" } ?? "—")
                                    .font(.title3.weight(.semibold)).monospacedDigit()
                                Text(r.played == 0 ? "not played" : "\(r.won) of \(r.played) complete")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(12)
                        .glassPanel(cornerRadius: 14)
                    }
                    let s = stats.snapshot
                    HStack(spacing: 10) {
                        metric("Anemones opened", "\(s.anemones)")
                        metric("Tiles washed", "\(s.washed)")
                    }
                    metric("Best daily streak", "\(s.dailyBestStreak)")
                }
                .padding(24)
            }
            .background(Appearance.shared.gameBackground)
            .navigationTitle("Play style")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func metric(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(value).font(.title3.weight(.semibold)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassPanel(cornerRadius: 14)
    }
}

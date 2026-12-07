import Charts
import SwiftUI

/// Community: this game's anonymous weekly activity, read from the Worker's
/// `GET /v1/community?product=` aggregate. Every game sees only its own
/// numbers, because the request carries `GameIdentity.current.product`.
/// Settings opens it from its own row above Support.
struct CommunityView: View {
    /// One screen, three states. The state must not live in the branch
    /// structure: a `Group` applies `.task` to each branch, so a branch switch
    /// tears the view down and cancels the fetch that caused the switch.
    private enum Phase {
        case loading
        case loaded(ESTCommunityStats)
        case unavailable
    }

    @State private var phase = Phase.loading
    @State private var reloadID = 0

    private var name: String { GameIdentity.current.name }

    var body: some View {
        List {
            switch phase {
            case .loading:
                HStack {
                    ProgressView()
                    Text("Loading…")
                        .foregroundStyle(.secondary)
                }
            case .loaded(let stats):
                content(stats)
            case .unavailable:
                Section {
                    Label(
                        ESTTelemetry.communityEndpoint == nil
                            ? "Not configured in this build."
                            : "Can't load community numbers.",
                        systemImage: "chart.bar"
                    )
                    Button("Try again") { reloadID += 1 }
                }
            }
        }
        .navigationTitle("Community")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reload(id: reloadID) }
        .task(id: reloadID) { await reload(id: reloadID) }
    }

    @ViewBuilder
    private func content(_ stats: ESTCommunityStats) -> some View {
        let weeks = Array(stats.weeklyActive.suffix(12))
        if weeks.isEmpty {
            Section {
                Text("No weeks reported yet.")
                    .foregroundStyle(.secondary)
            }
        } else {
            Section {
                chart(weeks, value: \.count, color: GameAccent.first.color)
            } header: {
                Text("Players per week")
            } footer: {
                Text("Each device that opened \(name) counts once a week. The last bar is this week so far.")
            }

            Section {
                chart(weeks, value: { $0.total("games_started") ?? $0.gamesStarted },
                      color: GameAccent.second.color)
            } header: {
                Text("Games per week")
            }
        }

        if let latest = stats.latest {
            Section(latest.inProgress ? "This week" : "Latest week") {
                row("Players", latest.reportingDevices)
                ForEach(latest.totals) { item in
                    row(Self.label(item.name), item.count)
                }
            }

            if !latest.modes.isEmpty {
                Section("Modes played") {
                    ForEach(latest.modes) { mode in
                        HStack {
                            Text(Self.label(mode.name))
                            Spacer()
                            Text(mode.percent.map { "\($0)%" } ?? "—")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
    }

    private struct Bar: Identifiable {
        let id: String
        let week: String
        let value: Int
        let inProgress: Bool
    }

    private func chart(
        _ weeks: [ESTCommunityStats.WeeklyActive],
        value: (ESTCommunityStats.WeeklyActive) -> Int?,
        color: Color
    ) -> some View {
        let bars = weeks.map {
            Bar(id: $0.period, week: Self.shortWeek($0.period),
                value: value($0) ?? 0, inProgress: $0.inProgress)
        }
        return Chart(bars) { bar in
            BarMark(
                x: .value("Week", bar.week),
                y: .value("Count", bar.value)
            )
            .foregroundStyle(color.opacity(bar.inProgress ? 0.45 : 1))
            .cornerRadius(3)
            .annotation(position: .top, spacing: 2) {
                if bar.value > 0 {
                    Text("\(bar.value)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
            }
        }
        .chartXAxis {
            AxisMarks { _ in
                AxisValueLabel().font(.caption2)
            }
        }
        .chartYAxis(.hidden)
        .frame(height: 160)
        .padding(.vertical, 8)
    }

    private func row(_ label: String, _ value: Int?) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value.map(String.init) ?? "—")
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
    }

    /// "2026-W50" → "W50".
    private static func shortWeek(_ period: String) -> String {
        period.split(separator: "-").last.map(String.init) ?? period
    }

    /// "cases_solved" → "Cases solved". Every game's keys read this way, so
    /// the shell needs no list of them.
    static func label(_ key: String) -> String {
        let words = key.replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    @MainActor
    private func reload(id: Int) async {
        guard ESTTelemetry.communityEndpoint != nil else {
            phase = .unavailable
            return
        }
        do {
            let result = try await ESTCommunityStatsClient.fetch()
            guard reloadID == id else { return }
            phase = .loaded(result)
        } catch {
            // A cancelled fetch means a newer reload replaced this one. Keep
            // the last good numbers when a refresh fails.
            guard reloadID == id, !Task.isCancelled else { return }
            if case .loaded = phase { return }
            phase = .unavailable
        }
    }
}

extension ESTCommunityStats.WeeklyActive {
    /// One of this game's totals by key, nil when absent or withheld.
    func total(_ key: String) -> Int? {
        totals.first { $0.name == key }?.count ?? nil
    }
}

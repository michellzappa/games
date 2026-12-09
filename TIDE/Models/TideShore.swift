import Foundation
import GridKit

/// The shores, in unlock order. A shore changes colour count and tile
/// count, never the rule. Numbers come from the rule probe
/// (`docs/tide.md` §5); a shore's numbers freeze at release, because a
/// change reshuffles every seeded pool.
enum TideShore: String, CaseIterable, Identifiable, Codable {
    case dawn, kelp, coral, moon, volcanic, frost

    var id: String { rawValue }

    var name: String {
        switch self {
        case .dawn: "Dawn Pools"
        case .kelp: "Kelp Forest"
        case .coral: "Coral Cove"
        case .moon: "Moon Tide"
        case .volcanic: "Volcanic Shore"
        case .frost: "Frost Pools"
        }
    }

    /// Colours in play, and the anemones a pool needs.
    var colours: Int {
        switch self {
        case .dawn: 6
        case .kelp: 7
        default: 8
        }
    }

    var tiles: Int {
        switch self {
        case .dawn: 28
        case .kelp: 32
        case .coral: 36
        case .moon: 32
        case .volcanic: 30
        case .frost: 28
        }
    }

    var subtitle: String { "\(colours) anemones, \(tiles) tiles" }

    var previous: TideShore? {
        let all = TideShore.allCases
        let i = all.firstIndex(of: self)!
        return i == 0 ? nil : all[i - 1]
    }
}

/// One playable pool: where it came from, its shore, and its seed.
struct TideLevel: Equatable, Hashable {
    enum Kind: Equatable, Hashable {
        case random
        case daily(String)
        case practice
    }

    let kind: Kind
    let shore: TideShore
    let seed: UInt64

    var title: String {
        switch kind {
        case .random: shore.name
        case .daily: "Daily Shore"
        case .practice: "Practice"
        }
    }

    /// Anemones the pool needs. Practice is a small pool: four colours.
    var colours: Int { kind == .practice ? 4 : shore.colours }
    var tiles: Int { kind == .practice ? 18 : shore.tiles }

    static func random(_ shore: TideShore) -> TideLevel {
        TideLevel(kind: .random, shore: shore, seed: UInt64.random(in: 0...UInt64.max))
    }

    /// Today's pool, the same for everyone: Coral Cove, one seed per UTC day.
    static func daily(_ date: Date = .now) -> TideLevel {
        TideLevel(kind: .daily(dayKey(date)), shore: .coral, seed: Seed.daily(date, salt: "tide"))
    }

    static func practice(seed: UInt64) -> TideLevel {
        TideLevel(kind: .practice, shore: .dawn, seed: seed)
    }

    func stack() -> [TideTile] {
        var generator = SeededGenerator(seed: seed)
        return TideTile.stack(count: tiles, colours: colours, using: &generator)
    }

    static func dayKey(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
}

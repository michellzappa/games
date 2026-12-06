import Foundation
import GridKit

/// The three packs. A case is `Seed.level(pack:index:)` run through the
/// generator, so a pack is a formula. Changing the pack id, the level
/// count, a theme, the clue vocabulary or the generator changes every case
/// players have seen: bump `generatorVersion`, which gives every pack a new
/// id and the daily a new salt.
enum AlibiPack: String, CaseIterable, Identifiable, Codable {
    case cottage, manor, hotel

    static let generatorVersion = 1
    static let levels = 30

    var id: String { rawValue }

    /// The pack id in seeds and in the level store.
    var storeID: String { "\(rawValue).v\(Self.generatorVersion)" }

    var name: String {
        switch self {
        case .cottage: "Cottage"
        case .manor: "Manor"
        case .hotel: "Grand Hotel"
        }
    }

    var spec: AlibiGenerator.Spec {
        switch self {
        case .cottage: .init(size: 5, rooms: 4, theme: .cottage, minTier: 1, maxTier: 1, attempts: 20)
        case .manor: .init(size: 6, rooms: 5, theme: .manor, minTier: 1, maxTier: 2, attempts: 20)
        case .hotel: .init(size: 8, rooms: 7, theme: .hotel, minTier: 2, maxTier: 3, attempts: 10)
        }
    }

    var subtitle: String { "\(spec.size) by \(spec.size), \(spec.size) people" }
}

/// One playable case: where it comes from and the seed that builds it.
struct AlibiLevel: Hashable, Identifiable {
    enum Kind: Hashable {
        case pack(AlibiPack, Int)
        case daily(String)
    }

    let kind: Kind
    let seed: UInt64
    let spec: AlibiGenerator.Spec

    var id: String {
        switch kind {
        case .pack(let pack, let index): "\(pack.storeID)/\(index)"
        case .daily(let day): "daily/\(day)"
        }
    }

    var title: String {
        switch kind {
        case .pack(let pack, let index): "\(pack.name) \(index + 1)"
        case .daily: "Daily case"
        }
    }

    static func pack(_ pack: AlibiPack, index: Int) -> AlibiLevel {
        AlibiLevel(kind: .pack(pack, index), seed: Seed.level(pack: pack.storeID, index: index), spec: pack.spec)
    }

    /// Today's case, the same for everyone: 6 by 6, tier 2, the theme
    /// turns with the UTC day.
    static func daily(_ date: Date = .now) -> AlibiLevel {
        let day = dayKey(date)
        let theme = AlibiTheme.all[Int(Seed.fnv(day) % UInt64(AlibiTheme.all.count))]
        let spec = AlibiGenerator.Spec(size: 6, rooms: 5, theme: theme, minTier: 2, maxTier: 2, attempts: 20)
        return AlibiLevel(kind: .daily(day), seed: Seed.daily(date, salt: "alibi.v\(AlibiPack.generatorVersion)"), spec: spec)
    }

    /// Builds the case. 8 by 8 can take a second: call it off the main
    /// actor.
    func makeCase() -> AlibiCase {
        var generator = SeededGenerator(seed: seed)
        return AlibiGenerator.generate(spec, using: &generator)
    }

    static func dayKey(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    static func == (a: AlibiLevel, b: AlibiLevel) -> Bool { a.id == b.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// Progress: per-case best time and stars, and the daily streak.
@Observable
final class AlibiProgress {
    static let shared = AlibiProgress()

    let levels = LevelStore(key: "alibiLevels")

    private(set) var dailyLastDay: String?
    private(set) var dailyStreak = 0

    private let defaults = UserDefaults.standard

    private init() {
        dailyLastDay = defaults.string(forKey: "alibiDailyLastDay")
        dailyStreak = defaults.integer(forKey: "alibiDailyStreak")
    }

    /// The first case in the pack not yet solved, or the last one.
    func nextIndex(in pack: AlibiPack) -> Int {
        (0..<AlibiPack.levels).first { !levels.record(pack: pack.storeID, index: $0).completed } ?? AlibiPack.levels - 1
    }

    func solvedCount(in pack: AlibiPack) -> Int {
        levels.completedCount(pack: pack.storeID, levels: AlibiPack.levels)
    }

    func dailySolved(_ day: String) -> Bool { dailyLastDay == day }

    /// Records a solved case. Returns true for a new personal best.
    @discardableResult
    func record(level: AlibiLevel, centiseconds: Int, stars: Int) -> Bool {
        switch level.kind {
        case .pack(let pack, let index):
            let before = levels.record(pack: pack.storeID, index: index).best
            levels.complete(pack: pack.storeID, index: index, score: centiseconds, stars: stars)
            return before.map { centiseconds < $0 } ?? true
        case .daily(let day):
            guard dailyLastDay != day else { return false }
            let yesterday = AlibiLevel.dayKey(Date.now.addingTimeInterval(-86_400))
            dailyStreak = dailyLastDay == yesterday ? dailyStreak + 1 : 1
            dailyLastDay = day
            defaults.set(day, forKey: "alibiDailyLastDay")
            defaults.set(dailyStreak, forKey: "alibiDailyStreak")
            return false
        }
    }
}
